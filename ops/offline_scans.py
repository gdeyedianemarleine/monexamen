"""Fetch published classroom scans once during packaging. Pin every byte to the reviewed inventory."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import time
from urllib.error import URLError
from urllib.request import HTTPRedirectHandler, build_opener
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PREFIX = 'assets/flutter_assets/assets/scans/'
INVENTORY = ROOT / 'offline/pages.json'
ORIGIN = 'https://monexamen.vercel.app/documents/'


class Direct(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def digest(data):
    return hashlib.sha256(data).hexdigest()


def paths(index, classes):
    by_id = {}
    for d in [*index.values(), *classes]:
        uid, count = d['id'], d['pages']
        if not re.fullmatch('[a-f0-9]{64}', uid) or not 1 <= count <= 10000 or by_id.setdefault(uid, count) != count:
            raise ValueError('Index non valide')
    names = ['index.json', 'classes.json']
    names.extend(f'{uid}/{n}.jpg' for uid in sorted(by_id) for n in range(1, by_id[uid]+1))
    if len(by_id) != 338 or len(names) != 10128:
        raise ValueError('Bibliothèque incomplète')
    return names


def inventory(folder):
    index, classes = [json.loads((folder / n).read_bytes()) for n in ('index.json', 'classes.json')]
    files = {name: digest((folder/name).read_bytes()) for name in paths(index, classes)}
    INVENTORY.write_text(json.dumps(files, indent=1)+'\n')


def fetch(folder, files):
    def get(pair):
        name, expected = pair
        path = folder / name
        if path.is_file() and digest(path.read_bytes()) == expected:
            return
        for attempt in range(5):
            try:
                with build_opener(Direct).open(ORIGIN+name, timeout=35) as resp:
                    data = resp.read(10*1024*1024+1)
                if digest(data) != expected:
                    raise ValueError(f'Empreinte différente pour {name}')
                path.parent.mkdir(exist_ok=True, parents=True)
                path.write_bytes(data)
                return
            except (OSError, URLError) as err:
                if attempt == 4 or getattr(err,'code',0) in (401,403,404):
                    raise
                time.sleep(2**attempt)
    for i in range(0, len(files), 400):
        with ThreadPoolExecutor(10) as pool:
            list(pool.map(get, list(files.items())[i:i+400]))
        print(min(len(files), i+400), 'fichiers vérifiés', flush=True)


def process(folder, mode, apk=None):
    if mode == 'index':
        return inventory(folder)
    files = json.loads(INVENTORY.read_bytes())
    if any(not re.fullmatch(r'(classes\.json|index\.json|[a-f0-9]{64}/[1-9][0-9]{0,3}\.jpg)', k) for k in files):
        raise ValueError('Chemin non autorisé')
    if mode == 'fetch':
        return fetch(folder, files)
    packed = json.loads((folder/'inventory.json').read_bytes())
    if list(packed) != [name.replace('.jpg', '.webp') for name in files]:
        raise ValueError('Inventaire compact incomplet')
    for key in ('index.json', 'classes.json'):
        if packed[key] != files[key]:
            raise ValueError('Index modifié')
    files = packed
    with ZipFile(apk, 'a' if mode == 'add' else 'r') as package:
        names = set(package.namelist())
        if mode == 'add' and any(name.startswith(PREFIX) for name in names):
            raise ValueError('Scans déjà intégrés')
        if mode == 'verify' and {name[len(PREFIX):] for name in names if name.startswith(PREFIX)} != set(files):
            raise ValueError('Inventaire APK incomplet')
        for name, sha in files.items():
            data = (folder / name).read_bytes() if mode == 'add' else package.read(PREFIX+name)
            if digest(data) != sha or (name.endswith('.webp') and (data[:4] != b'RIFF' or data[8:12] != b'WEBP')):
                raise ValueError(name)
            if mode == 'add':
                package.writestr(PREFIX+name, data)
        index, classes = [json.loads(package.read(PREFIX+n)) for n in ('index.json','classes.json')]
        if [n.replace('.jpg', '.webp') for n in paths(index, classes)] != list(files):
            raise ValueError('Incohérence des index')
    print(len(files)-2, 'pages vérifiées')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['index','fetch','add','verify'])
    parser.add_argument('folder', type=Path)
    parser.add_argument('apk', nargs='?', type=Path)
    args = parser.parse_args()
    process(args.folder, args.mode, args.apk)
