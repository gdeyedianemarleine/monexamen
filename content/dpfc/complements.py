"""Rattachements éditoriaux des exercices issus des documents de classe."""
import json
from pathlib import Path

ROOT = Path(__file__).parent


def attach(rows):
    units = {u['id']: u for u in json.loads((ROOT / 'progression.json').read_text(encoding='utf8'))}
    links = json.loads((ROOT / 'complements.json').read_text(encoding='utf8'))
    for number, row in enumerate(rows, 376):
        item = links.pop(str(number), None)
        if item is None:
            continue
        doc = row['content']
        unit = units[item['unit']]
        scope = '3e' if doc['level'] == 'BEPC' else 'Tle ' + '-'.join(row['series'])
        if (doc['title'] != item['title'] or doc['subject'] != unit['subject']
                or doc['level'] != unit['level'] or scope != unit['scope']
                or item['status'] not in ('direct', 'appui') or row['ref']['urls']):
            raise ValueError(f'Rattachement à réexaminer pour {number}')
        label = 'Appui' if item['status'] == 'appui' else 'Notion travaillée'
        row['ref'] = dict(row['ref'], status=item['status'], page=unit['page'],
                          urls=[unit['url']], topic=f"{label} · {unit['id']} · {doc['skill']} "
                          "Exercice MISSION sans visa institutionnel.")
    if links:
        raise ValueError('Activités manquantes dans la collection')
    return rows
