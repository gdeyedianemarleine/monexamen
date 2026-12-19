"""Export the reviewed release with stable local identifiers, never using the server."""
from pathlib import Path
import sys
import json
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import extension_lessons
import release_lessons
import tech_lessons
from approvals import digest


def export():
    data = []
    for name, module in [('release', release_lessons), ('technical', tech_lessons), ('extension', extension_lessons)]:
        manifest = json.loads((ROOT / f'content/{name}.json').read_text(encoding='utf8'))
        if manifest != module.manifest():
            raise ValueError(f'Registre périmé : {name}')
        docs = ([doc for doc, _ in module.collection().values()] if name == 'release'
                else [item['content'] for item in module.collection()])
        for doc in docs:
            key = digest(doc)
            meta = manifest.pop(key)
            row = dict(id=key[:32], version=1, content=doc, ref=meta['ref'], order=meta['number'])
            if 'series' in meta:
                row['series'] = meta['series']
            data.append(row)
    if [r['order'] for r in data] != list(range(1, 600)):
        raise ValueError('Catalogue incomplet')
    return json.dumps(dict(role=None, lessons=data), ensure_ascii=False, separators=(',', ':')) + '\n'


if __name__ == '__main__':
    (ROOT / 'mobile/assets/offline.json').write_text(export(), encoding='utf8')
