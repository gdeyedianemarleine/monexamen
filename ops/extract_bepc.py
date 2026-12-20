"""Stage BEPC transcripts from local sources, strictly excluding correction pages.

Usage: python ops/extract_bepc.py SOURCE_DIR PRIVATE_CACHE PRIVATE_JSON
Requires Pillow, PyMuPDF, Tesseract 5 and fra, eng, spa and deu traineddata.
SOURCE_DIR contains <reference>.pdf and its corresponding <reference>.url.
Diagrams, musical scores, mathematical formulae and tables need manual review.
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'mobile/assets/epreuves.json'
INDEX = ROOT / 'mobile/assets/documents.json'
LANGUAGE = {'Anglais': 'eng+fra', 'Allemand': 'deu+fra', 'Espagnol': 'spa+fra'}


def pages_for(row, papers, total):
    first = row['page']
    same = [c['page'] for c in row['corrections'] if c['url'] == row['url']]
    last = min(same or [total+1])-1
    if not 1 <= first <= last <= total or last-first > 2:
        raise ValueError(f'Plage à contrôler pour {row["title"]}')
    if any(x is not row and x['url'] == row['url'] and first <= x['page'] <= last for x in papers):
        raise ValueError(f'Sujets superposés pour {row["title"]}')
    return list(range(first, last+1))


def papers(folder):
    import fitz
    index = json.loads(INDEX.read_bytes())
    rows = json.loads(CATALOG.read_bytes())
    selected = [r for r in rows if r['exam'] == 'BEPC' and r['kind'] == 'annale']
    digests = {}
    for row in selected:
        key = re.search(r'/(\d+)-[^/]+/file$', row['url'])[1]
        pdf = folder / (key+'.pdf')
        if pdf not in digests:
            digests[pdf] = sha256(pdf.read_bytes()).hexdigest()
        record = index[row['url']]
        if (folder / (key+'.url')).read_text().strip() != row['url'] or digests[pdf] != record['id']:
            raise ValueError(f'Référence ou empreinte incorrecte, sujet {key}')
        with fitz.open(pdf) as doc:
            if len(doc) != record['pages']:
                raise ValueError(f'Pagination incorrecte, sujet {key}')
            yield row, pdf, pages_for(row, selected, len(doc)), digests[pdf]


def extract(pdf, n, language, cache, digest):
    import fitz
    variant = '-local' if pdf.stem == '16647' else ''
    file = cache / f'{pdf.stem}-{n}-{digest[:12]}-{language}{variant}.txt'
    if file.is_file():
        return file.read_text(encoding='utf8')
    with fitz.open(pdf) as doc:
        page = doc[n-1]
        scale = min(3.0, 2350/max(page.rect.width, page.rect.height))
        pix = page.get_pixmap(matrix=fitz.Matrix(scale, scale), colorspace=fitz.csGRAY, alpha=False)
        data = pix.tobytes('png')
        # Une prise de vue sur papier froissé nécessite un contraste local.
        if pdf.stem == '16647':
            from io import BytesIO
            from PIL import Image, ImageFilter, ImageChops
            image = Image.open(BytesIO(data))
            background = image.filter(ImageFilter.GaussianBlur(13))
            buf = BytesIO()
            ImageChops.subtract(image, background, 0.25, 232).save(buf, 'PNG')
            data = buf.getvalue()
    job = subprocess.run(['tesseract', 'stdin', 'stdout', '--dpi', '200', '-l', language, '--psm', '6' if pdf.stem == '16647' else '3'],
                         input=data, capture_output=True, timeout=90, check=True,
                         env={**os.environ, 'OMP_THREAD_LIMIT':'1'})
    if b'Failed loading language' in job.stderr:
        raise ValueError(f'Modèle OCR manquant pour {language}')
    text = job.stdout.decode()
    file.write_text(text, encoding='utf8')
    print(pdf.name, n, len(text), flush=True)
    return text


def build(folder, cache, out):
    for path in (cache, out):
        if path.resolve().is_relative_to(ROOT):
            raise ValueError('Utiliser un dossier de révision hors dépôt')
    cache.mkdir(exist_ok=True, parents=True)
    inputs = list(papers(folder))
    output = []
    with ProcessPoolExecutor(4) as pool:
        jobs = []
        for r, pdf, pages, digest in inputs:
            lang = LANGUAGE.get(r['subject'], 'fra')
            jobs.append([pool.submit(extract, pdf, n, lang, cache, digest) for n in pages])
        for (r, pdf, pages, digest), pending in zip(inputs, jobs):
            chunks = [job.result().strip() for job in pending]
            if any(len(p) < 350 for p in chunks):
                raise ValueError(f'Relecture OCR nécessaire, {pdf.name}, pages {pages}')
            uid = sha256((digest+'#'+str(r['page'])).encode()).hexdigest()
            output.append(dict(id=uid, title=r['title'], year=r['year'], level='BEPC',
                               series=[], subject=r['subject'], kind='Annale',
                               text='\f'.join(chunks), sha256=digest))
    if not output or len({x['id'] for x in output}) != len(output):
        raise ValueError('Énoncés absents ou dupliqués')
    out.parent.mkdir(exist_ok=True, parents=True)
    with NamedTemporaryFile('w', dir=out.parent, delete=False, encoding='utf8') as stream:
        json.dump(output, stream, ensure_ascii=False, indent=1)
    Path(stream.name).replace(out)
    print(len(output), 'annales,', sum(len(pages) for _, _, pages, _ in inputs), 'pages')


if __name__ == '__main__':
    os.umask(0o077)
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ('folder', 'cache', 'out'):
        cli.add_argument(key, type=Path)
    build(**vars(cli.parse_args()))
