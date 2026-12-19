"""Compile the reviewed content into one offline file, without any service configuration."""
import base64
import hashlib
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import extension_lessons
import release_lessons
import tech_lessons
from ops.audit_catalogue import audit


def catalogue():
    docs = [d for d, _ in release_lessons.collection().values()]
    docs.extend(row['content'] for row in tech_lessons.collection() + extension_lessons.collection())
    return [dict(n=n, subject=subject, level=level, series=series.split(', ') if series else [],
                 title=title, status=status, pages=pages, skill=doc['skill'],
                 blocks=[dict(type=b['type'], **b['data']) for b in doc['blocks'] if b['type'] != 'lab'])
            for doc, (n, subject, level, series, title, status, pages, *_) in zip(docs, audit(), strict=True)]


def render():
    data = json.dumps(catalogue(), ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
    script = (HERE/'reader.js').read_text(encoding='utf8').replace('/*DATA*/', data)
    digest = base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
    return (HERE/'index.html').read_text(encoding='utf8').replace('HASH', digest).replace('/*SCRIPT*/', script)


if __name__ == '__main__':
    Path(sys.argv[1]).write_bytes(render().encode())
