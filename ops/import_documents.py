"""Build the public page reader from reviewed references. Run outside the web service."""
import argparse
from concurrent.futures import ProcessPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from urllib.parse import urlsplit
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
INDEX = ROOT / 'mobile/assets/documents.json'
LIMIT = 64 * 1024 * 1024


def check_url(url):
    p = urlsplit(url)
    if (p.scheme != 'https' or p.netloc not in {'dpfc-ci.net', 'ecole-ci.org',
            'www.fomesoutra.com', 'fomesoutra.com'} or p.fragment or p.query
            or not p.path.lower().endswith(('.doc', '.docx', '.pdf', '/file'))
            or any(c.isspace() or c == chr(92) for c in url)):
        raise ValueError('Source non autorisée')
    return url


class ReviewedRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, check_url(newurl))


def references():
    result = {}
    rows = json.loads((ROOT/'content/dpfc/epreuves.json').read_text())
    for row in rows:
        for item in [row, *row.get('corrections', [])]:
            url = check_url(item['url'])
            result[url] = max(result.get(url, 1), item.get('end', item['page']))
    for src in json.loads((ROOT/'content/dpfc/sources.json').read_text()):
        result[check_url(src['url'])] = src['pages']
    return result


def get_file(url, cache, expected, refresh):
    key = hashlib.sha256(url.encode()).hexdigest()
    path = cache/key
    if refresh or not path.exists():
        with urllib.request.build_opener(ReviewedRedirect).open(check_url(url), timeout=50) as response:
            data = response.read(LIMIT + 1)
        if len(data) > LIMIT or not data.startswith((b'%PDF-',b'PK\x03\x04',bytes.fromhex('d0cf11e0a1b11ae1'))):
            raise ValueError('Fichier invalide')
        pending = cache/(key+'.pending')
        pending.write_bytes(data)
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError('Nouvelle version à vérifier')
        pending.replace(path)
    if path.stat().st_size > LIMIT or hashlib.sha256(path.read_bytes()).hexdigest() != expected:
        raise ValueError('Empreinte différente')
    return path


def convert(path, url, work):
    suffix = Path(urlsplit(url).path).suffix.lower()
    if suffix not in ('.doc','.docx'):
        return path
    source = work/('source'+suffix)
    shutil.copyfile(path,source)
    subprocess.run(['soffice','-env:UserInstallation='+(work/'profile').as_uri(),
                    '--headless','--norestore','--convert-to','pdf','--outdir',str(work),str(source)],
                    timeout=75,check=True,stdout=subprocess.DEVNULL)
    return work/'source.pdf'


def render(task):
    import fitz
    url, meta, cache, dest, refresh = task
    key = meta['id']
    folder = dest/key
    folder.mkdir(exist_ok=True)
    path = get_file(url,cache,key,refresh)
    with tempfile.TemporaryDirectory() as temp:
        pdf = convert(path,url,Path(temp))
        with fitz.open(stream=pdf.read_bytes(),filetype='pdf') as document:
            if document.needs_pass or not 1 <= document.page_count <= 500:
                raise ValueError('Pagination invalide')
            text = []
            for n,page in enumerate(document,1):
                out = folder/f'{n}.jpg'
                text.append(page.get_text()[:120000])
                if out.exists() and out.stat().st_size:
                    continue
                scale = 1510/max(page.rect.width,page.rect.height)
                pix = page.get_pixmap(matrix=fitz.Matrix(scale,scale),alpha=False,annots=True)
                tmp = folder/f'{n}.tmp'
                tmp.write_bytes(pix.tobytes('jpeg',jpg_quality=77))
                tmp.replace(out)
            (cache/(key+'.txt')).write_text('\f'.join(text),encoding='utf8')
            return url,dict(id=key,pages=document.page_count)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('dest',type=Path)
    parser.add_argument('--refresh',action='store_true')
    parser.add_argument('--workers',type=int,default=2,choices=range(1,5))
    args = parser.parse_args()
    if args.cache.resolve().is_relative_to(ROOT) or args.dest.resolve().is_relative_to(ROOT):
        raise SystemExit('Utilisez deux répertoires hors dépôt.')
    for folder in (args.cache,args.dest):
        folder.mkdir(parents=True,exist_ok=True)
    index = json.loads(INDEX.read_text())
    needed = references()
    if index.keys()!=needed.keys():
        raise SystemExit('Contrôler les nouvelles sources et leurs empreintes.')
    tasks = [(url,meta,args.cache,args.dest,args.refresh) for url,meta in index.items()]
    with ProcessPoolExecutor(args.workers) as pool:
        for n,(url,item) in enumerate(pool.map(render,tasks),1):
            if item!=index[url] or item['pages']<needed[url]:
                raise ValueError('Pagination à revoir pour '+item['id'])
            if n%10==0: print(n,'documents traités',flush=True)
    tmp = args.dest/'index.tmp'
    shutil.copyfile(INDEX,tmp)
    tmp.replace(args.dest/'index.json')
    print(len(index),'documents prêts')


if __name__=='__main__':
    main()
