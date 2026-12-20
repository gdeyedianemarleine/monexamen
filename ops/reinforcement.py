"""Additional practice for the 406 activities in the December review.

Preserve Android 0.13's five-block workshop contract. Course questions are
inserted before the summary. Workshops get linked practice sheets by class.
Never infer a curriculum decision or carry a visa onto a new digest.
"""
from collections import defaultdict
from functools import lru_cache
from hashlib import sha256
import json
from pathlib import Path
import re

from approvals import digest

ROOT = Path(__file__).resolve().parents[1] / 'content/dpfc'
TARGETS = json.loads((ROOT / 'relecture406.json').read_bytes())
BLOCK = 'application-406'


@lru_cache(maxsize=1)
def catalogue():
    tasks = {}
    prompts = set()
    for suffix in 'abcde':
        path = ROOT / f'renfort_{suffix}.json'
        for key, fields in json.loads(path.read_bytes()).items():
            if (key not in TARGETS or key in tasks or not isinstance(fields, list)
                    or len(fields) != 5 or any(not isinstance(s, str) or not s.strip()
                    or len(s) > 1500 or re.search(r'https?://|www\.|@', s, re.I) for s in fields)):
                raise ValueError(f'Exercice de renforcement incorrect {key}')
            text, right, wrong1, wrong2, solution = fields
            if (len({s.strip().casefold() for s in fields[1:4]}) != 3 or text in prompts
                    or (TARGETS[key][2] == 'Atelier') != (suffix == 'e')):
                raise ValueError(f'Doublon ou rattachement incorrect {key}')
            prompts.add(text)
            pos = int(sha256(key.encode()).hexdigest()[:8], 16) % 3
            choices = [wrong1, wrong2]
            choices.insert(pos, right)
            tasks[key] = dict(text=text, options=choices, answer=pos, feedback=solution)
    if set(tasks) != set(TARGETS):
        raise ValueError('Exercices manquants')
    return tasks


def question(key):
    task = catalogue()[key]
    return dict(id=BLOCK, schema=1, type='choice', alt='', settings=dict(points=1),
                data=dict(task, options=list(task['options'])))


def course(row):
    key = row['id']
    record = TARGETS.get(key)
    doc = row['content']
    if not record or record[2] != 'Cours' or digest(doc) != record[1]:
        return row
    blocks = list(doc['blocks'])
    if any(b['id'] == BLOCK for b in blocks):
        raise ValueError('Identifiant de question déjà utilisé')
    index = next(i for i,b in enumerate(blocks) if b['type'] == 'summary')
    blocks.insert(index, question(key))
    return dict(row, content=dict(doc, blocks=blocks), version=row['version'] + 1)


def original(row):
    """Recognize only the exact, reproducible extension of a registered lesson."""
    key = row.get('id')
    if key not in TARGETS or TARGETS[key][2] != 'Cours' or row.get('version') != 2:
        return row
    doc = row['content']
    blocks = [b for b in doc['blocks'] if b['id'] != BLOCK]
    candidate = dict(row, version=1, content=dict(doc, blocks=blocks))
    if digest(candidate['content']) == TARGETS[key][1] and course(candidate) == row:
        return candidate
    return row


def sheets(workshops):
    """Emit only questions for intact workshops still present in this release."""
    groups = defaultdict(list)
    for row in workshops:
        entry = TARGETS.get(row['id'])
        if not entry or entry[2] != 'Atelier':
            continue
        doc = row['content']
        if digest(doc) != entry[1] or sorted(row['series'] or ['3e']) != sorted(entry[3]):
            continue
        groups[doc['level'], doc['subject'], tuple(sorted(row['series']))].append(row)
    for (level, subject, tracks), rows in sorted(groups.items()):
        for start in range(0, len(rows), 10):
            batch = sorted(rows, key=lambda r:r['id'])[start:start+10]
            links = [row['id'] for row in batch]
            sections, quiz = [], []
            for i, row in enumerate(batch):
                doc = row['content']
                task = question(row['id'])['data']
                sections.append([doc['title'], doc['blocks'][0]['data']['text']])
                quiz.append([i, task['text'], task['options'], task['answer'], task['feedback']])
            group = ', '.join(tracks) or '3e'
            title = f'Renforcement · {subject} · {group} · {start//10+1}'
            yield dict(id=digest([title, links, quiz])[:24], level=level, series=list(tracks),
                       subject=subject, kind='Exercice', title=title, watermark='MISSION BEPC & BAC',
                       year='', related=links, sections=sections, quiz=quiz, count=len(batch),
                       questions=len(quiz))
