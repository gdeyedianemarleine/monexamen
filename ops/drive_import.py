"""Synchronise the approved public Drive folder to a private inbox. No browser session."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from html import unescape
import json
import os
from pathlib import Path
import re
import tempfile
from urllib.parse import urlsplit
from urllib.request import build_opener, HTTPRedirectHandler
import hashlib

ID = re.compile('[A-Za-z0-9_-]{18,110}')
LIMIT = 64*1024*1024
TYPES = {'.pdf':b'%PDF-', '.doc':bytes.fromhex('d0cf11e0a1b11ae1'), '.docx':b'PK\x03\x04', '.dotx':b'PK\x03\x04'}


class OnlyGoogle(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        p=urlsplit(newurl)
        if p.scheme!='https' or p.netloc not in ('drive.google.com','drive.usercontent.google.com'):
            raise ValueError('Redirection non autorisée')
        return super().redirect_request(req,fp,code,msg,headers,newurl)


def get(url,limit):
    with build_opener(OnlyGoogle).open(url,timeout=60) as response:
        data=response.read(limit+1)
    if len(data)>limit:
        raise ValueError('Fichier trop volumineux')
    return data


def entries(source):
    for block in source.split('id="entry-')[1:]:
        key=block.split('"',1)[0]
        title=re.search(r'class="flip-entry-title">([^<]+)</div>',block)
        if not ID.fullmatch(key) or not title:
            raise ValueError('Index illisible')
        yield key,unescape(title[1]),'/drive/folders/'+key in block


def catalogue(folder, read=get):
    result={}
    visited=set()
    def walk(key,label):
        if not ID.fullmatch(key) or len(visited)>100 or len(result)>1000:
            raise ValueError('Vérifier le périmètre du dossier')
        if key in visited:
            return
        visited.add(key)
        page=read('https://drive.google.com/embeddedfolderview?id='+key,4*1024*1024).decode()
        links=list(entries(page))
        if not links:
            raise ValueError('Dossier vide ou non partagé')
        for file_id,name,directory in links:
            if directory:
                walk(file_id,label+name+'/')
            else:
                result[file_id]=label+name
    walk(folder,'')
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inbox',type=Path)
    args=parser.parse_args()
    if args.inbox.resolve().is_relative_to(Path(__file__).resolve().parents[1]):
        raise SystemExit('Choisir un dossier privé hors du dépôt.')
    os.umask(0o077)
    items=catalogue(os.environ['MISSION_DRIVE_FOLDER'])
    folder=args.inbox/'files'
    folder.mkdir(exist_ok=True,parents=True)
    def fetch(key):
        name=items[key]
        ext=Path(name).suffix.lower()
        if ext not in TYPES:
            return dict(name=name,status='unsupported')
        try:
            data=get('https://drive.usercontent.google.com/download?id='+key+'&export=download',LIMIT)
            if not data.startswith(TYPES[ext]):
                raise ValueError('Format de fichier inattendu')
            digest=hashlib.sha256(data).hexdigest()
            dst=folder/(digest+ext)
            if not dst.exists():
                with tempfile.NamedTemporaryFile(dir=folder,delete=False) as stream:
                    stream.write(data)
                Path(stream.name).replace(dst)
            return dict(name=name,sha256=digest,bytes=len(data),status='review')
        except (OSError, ValueError):
            return dict(name=name,status='unavailable')
    with ThreadPoolExecutor(3) as pool:
        result=dict(zip(items,pool.map(fetch,items)))
    tmp=args.inbox/'incoming.tmp'
    tmp.write_text(json.dumps(result,ensure_ascii=False,indent=2))
    tmp.replace(args.inbox/'incoming.json')
    failed=sum(row['status']!='review' for row in result.values())
    print(len(items),'fichiers recensés,',failed,'à vérifier avant import')
    if failed:
        raise SystemExit(2)


if __name__=='__main__':
    main()
