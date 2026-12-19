"""Contrôle documentaire du catalogue. Aucune écriture de visa."""
import csv
import json
from pathlib import Path
import sys
from urllib.parse import urldefrag

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import extension_lessons
import release_lessons
import tech_lessons
from approvals import digest
from server import validate


def audit():
    dpfc = ROOT / 'content/dpfc'
    sources = {s['url']: s for s in json.loads((dpfc/'sources.json').read_text(encoding='utf8'))}
    units = json.loads((dpfc/'progression.json').read_text(encoding='utf8'))
    docs = [d for d, _ in release_lessons.collection().values()]
    docs.extend(r['content'] for r in tech_lessons.collection() + extension_lessons.collection())
    entries = {}
    for name in ('release', 'technical', 'extension'):
        entries.update(json.loads((ROOT / f'content/{name}.json').read_text(encoding='utf8')))
    for i, doc in enumerate(docs, 1):
        validate(doc)
        key = digest(doc)
        meta = entries.pop(key)
        ref = meta['ref']
        if meta['number'] != i:
            raise ValueError(doc['title'])
        status = {'direct': 'Direct', 'appui': 'Appui', 'revision': 'Référentiel à obtenir'}[ref['status']]
        pages, scopes = [], set()
        if ref['status'] != 'revision':
            for url in ref['urls']:
                base, fragment = urldefrag(url)
                source = sources[base]
                page = int(fragment.removeprefix('page='))
                if fragment != f'page={page}' or not 1 <= page <= source['pages']:
                    raise ValueError(url)
                pages.append(f"{source['id']} p. {page}")
                found = {p['scope'] for p in units if p['level'] == doc['level']
                         and p['subject'] == doc['subject'] and p['url'] == url}
                if not found:
                    if ref['status'] != 'appui' or doc['subject'] != 'Allemand' or i not in (103, 104):
                        raise ValueError((i, url))
                    found = {'Acquis antérieur'}
                scopes.update(found)
            if not pages:
                raise ValueError(doc['title'])
        yield [i, doc['subject'], doc['level'], ', '.join(meta.get('series', [])),
               doc['title'], status, ', '.join(pages), ', '.join(sorted(scopes)),
               doc['skill'], ref['topic'], ' | '.join(ref['urls']), key]
    if entries:
        raise ValueError('Registre incomplet')


if __name__ == '__main__':
    rows = list(audit())
    writer = csv.writer(sys.stdout)
    writer.writerow(['N°', 'Discipline', 'Niveau', 'Filtre série', 'Activité', 'Rattachement',
                     'Page DPFC', 'Classes sur la page', 'Objectif', 'Portée', 'Sources', 'SHA256'])
    writer.writerows(rows)
