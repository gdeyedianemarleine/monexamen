"""Synchronisation incrémentale des supports du dossier Drive public.

Le rappel skip(id, nom, version) consulte un registre externe. Les métadonnées
sans version sont systématiquement retéléchargées. Les entrées retirées sortent
de incoming.json mais les fichiers privés par empreinte ne sont pas détruits.
"""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import argparse
import json
import os
from pathlib import Path
import re
from tempfile import NamedTemporaryFile
from http.client import HTTPException
from urllib.request import build_opener, Request, HTTPRedirectHandler
from urllib.parse import urlsplit

if __package__:
    from . import drive_import
else:
    import drive_import

ROOT = Path(__file__).resolve().parents[1]
TYPES = {**drive_import.TYPES, '.jpg': b'\xff\xd8\xff', '.jpeg': b'\xff\xd8\xff',
         '.png': b'\x89PNG\r\n\x1a\n', '.webp': b'RIFF', '.txt': b''}
DOC = re.compile(r'href="https://docs\.google\.com/document/d/([A-Za-z0-9_-]{18,110})(?:[?/#"]|$)')


class _OnlyDocs(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        url = urlsplit(newurl)
        if (url.scheme != 'https' or not re.fullmatch(
                r'(?:docs\.google\.com|[a-z0-9-]+-docs\.googleusercontent\.com|docs\.googleusercontent\.com)',
                url.netloc)):
            raise ValueError('Redirection de document non autorisée')
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def _valid(data, ext):
    if not data or len(data) > drive_import.LIMIT or not data.startswith(TYPES[ext]):
        return False
    if ext == '.webp':
        return data[8:12] == b'WEBP'
    if ext == '.txt':
        text = data.decode('utf-8-sig').strip()
        return bool(text) and '\0' not in text and not text.lower().startswith(('<!doctype', '<html'))
    return True


def _save(path, data):
    with NamedTemporaryFile(dir=path.parent, delete=False) as output:
        tmp = Path(output.name)
        try:
            output.write(data)
            output.close()
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


def _version(headers):
    marker = (headers.get('ETag') or headers.get('X-Goog-Generation')
              or headers.get('Last-Modified'))
    if not marker:
        return ''
    length = headers.get('Content-Length', '')
    return sha256(f'{marker}\n{length}'.encode()).hexdigest()


def _open(key, method, google_doc=False):
    if google_doc:
        url = 'https://docs.google.com/document/d/' + key + '/export?format=docx'
        return build_opener(_OnlyDocs).open(Request(url, method=method), timeout=60)
    request = Request('https://drive.usercontent.google.com/download?id=' + key +
                      '&export=download', method=method)
    return build_opener(drive_import.OnlyGoogle).open(request, timeout=60)


def _cached(row, version, ext, files):
    if (not version or row.get('version') != version or row.get('status') != 'review'
            or not re.fullmatch('[0-9a-f]{64}', row.get('sha256', ''))):
        return False
    path = files / (row['sha256'] + ext)
    if path.is_symlink() or not path.is_file() or path.stat().st_size != row.get('bytes'):
        return False
    if path.stat().st_size > drive_import.LIMIT:
        return False
    return sha256(path.read_bytes()).hexdigest() == row['sha256']


def collect(folder: str, inbox: Path, skip=None) -> dict:
    """Return and atomically save current membership, including failed items.

    If listing fails the previous membership stays intact. A download failure
    returns unavailable and is retried at the next call. The optional skip
    predicate must support concurrent calls and match a known file version.
    """
    inbox = Path(inbox).resolve()
    if inbox.is_relative_to(ROOT):
        raise ValueError('Choisir une boîte de réception privée hors du dépôt.')
    docs = set()

    def listing(url, limit):
        html = drive_import.get(url, limit)
        docs.update(DOC.findall(html.decode()))
        return html

    items = drive_import.catalogue(folder, read=listing)
    if not items or len(items) > 1000 or not all(drive_import.ID.fullmatch(k) for k in items):
        raise ValueError('Inventaire Drive invalide')
    inbox.mkdir(parents=True, exist_ok=True, mode=0o700)
    files = inbox / 'files'
    index = inbox / 'incoming.json'
    if files.is_symlink() or index.is_symlink():
        raise ValueError('Lien symbolique interdit')
    files.mkdir(mode=0o700, exist_ok=True)
    old = json.loads(index.read_bytes()) if index.is_file() else {}

    def fetch(key):
        name = items[key]
        google_doc = key in docs
        if google_doc and not name.lower().endswith('.docx'):
            name += '.docx'
        ext = Path(name).suffix.lower()
        row = dict(name=name, version='')
        if ext not in TYPES:
            return dict(row, status='unsupported')
        previous = old.get(key, {})
        if skip is not None or previous.get('version'):
            try:
                with _open(key, 'HEAD', google_doc) as head:
                    row['version'] = _version(head.headers)
            except (OSError, ValueError, HTTPException):
                # Some public endpoints accept GET only.
                pass
            if row['version']:
                if skip and skip(key, name, row['version']):
                    return dict(row, status='skipped')
                if _cached(previous, row['version'], ext, files):
                    return dict(row, status='review', sha256=previous['sha256'],
                                bytes=previous['bytes'])
        try:
            with _open(key, 'GET', google_doc) as response:
                row['version'] = _version(response.headers)
                if int(response.headers.get('Content-Length', '0')) > drive_import.LIMIT:
                    raise ValueError('Fichier trop volumineux')
                data = response.read(drive_import.LIMIT + 1)
                if not _valid(data, ext):
                    raise ValueError('Format non reconnu')
                if response.headers.get('Content-Length') and len(data) != int(response.headers['Content-Length']):
                    raise ValueError('Réponse tronquée')
        except (OSError, ValueError, HTTPException):
            return dict(row, status='unavailable')
        digest = sha256(data).hexdigest()
        _save(files / (digest + ext), data)
        return dict(row, status='review', sha256=digest, bytes=len(data))

    with ThreadPoolExecutor(4) as workers:
        snapshot = dict(zip(items, workers.map(fetch, items)))
    _save(index, json.dumps(snapshot, ensure_ascii=False, indent=2).encode())
    return snapshot


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inbox', type=Path)
    args = parser.parse_args()
    result = collect(os.environ['MISSION_DRIVE_FOLDER'], args.inbox)
    print(len(result), 'entrées dont', sum(r['status'] == 'review' for r in result.values()),
          'fichiers disponibles pour relecture')
