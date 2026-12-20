"""Regenerate Flutter assets from a trusted private studio into a fresh folder."""
import argparse
import json
import os
from pathlib import Path
import re
import sqlite3


def save(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), encoding='utf8')


def restore(database, destination):
    db = sqlite3.connect(database.resolve().as_uri() + '?mode=ro', uri=True)
    db.row_factory = sqlite3.Row
    destination.mkdir(parents=True, exist_ok=False)
    stamp = 'MISSION BEPC & BAC'
    index = []
    for source in db.execute('SELECT id,title,level,series,year,subject,kind FROM sources WHERE visible=1 ORDER BY rowid'):
        row = dict(source)
        key = row['id']
        row['series'] = json.loads(row['series'])
        if not re.fullmatch('[a-f0-9]{24}', key) or row['level'] not in ('BEPC', 'BAC'):
            raise ValueError(key)
        parts = [list(r) for r in db.execute('SELECT heading,body FROM sections WHERE source_id=? ORDER BY ordinal', (key,))]
        related = [r[0] for r in db.execute('SELECT lesson_id FROM related WHERE source_id=? ORDER BY lesson_id', (key,))]
        quiz = []
        for i, prompt, choices, answer, original in db.execute(
                'SELECT ordinal,prompt,options,answer,feedback FROM quizzes WHERE source_id=? ORDER BY rowid', (key,)):
            options = json.loads(choices)
            if original not in parts[i][1] or prompt.replace('____', options[answer]).lower() != original.lower():
                raise ValueError(f'Question à réviser, {key}, section {i+1}')
            quiz.append([i, prompt, options, answer, original])
        row.update(count=len(parts), questions=len(quiz), related=related)
        index.append(row)
        save(destination / (key + '.json'), dict(watermark=stamp, id=key, sections=parts, quiz=quiz))
    db.close()
    save(destination / 'index.json', dict(watermark=stamp, sources=index))


if __name__ == '__main__':
    os.umask(0o077)
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('database', type=Path)
    cli.add_argument('destination', type=Path)
    restore(**vars(cli.parse_args()))
