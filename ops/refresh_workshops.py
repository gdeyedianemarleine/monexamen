"""Refresh the private Drive inbox and stage an interactive JSON release for review."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import NamedTemporaryFile

from drive_sources import build, private, registry
from workshops import compile_rows


def stage(inbox, curated):
    snapshot = inbox.parent / (inbox.name + '-texts.json')
    build(inbox, snapshot, curated=curated)
    source = json.loads(snapshot.read_bytes())
    pack, report = compile_rows(source)
    if any(not titles for titles in report.values()):
        raise ValueError('Ajouter les règles des notions non reconnues avant publication.')
    pending = json.loads((inbox/'incoming.json').read_bytes())
    included = {row['sha256'] for row in registry()}
    review = dict(coverage=report, pending=[
        item for item in pending.values() if item.get('sha256') not in included
    ])
    (inbox/'review.json').write_text(json.dumps(review, ensure_ascii=False, indent=2))
    with NamedTemporaryFile('w', encoding='utf8', dir=inbox, delete=False) as file:
        file.write(json.dumps(pack, ensure_ascii=False, indent=1)+'\n')
    Path(file.name).replace(inbox/'workshops.json')
    print(len(pack['lessons']), 'ateliers prêts à relire.', len(review['pending']),
          'entrées hors registre à examiner dans le studio privé.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inbox', type=Path)
    parser.add_argument('--curated', type=Path, action='append', default=[])
    parser.add_argument('--local', action='store_true', help='Utiliser la dernière collecte sans accès réseau')
    args = parser.parse_args()
    os.umask(0o077)
    inbox = private(args.inbox.resolve())
    if not args.local:
        if not os.environ.get('MISSION_DRIVE_FOLDER'):
            raise SystemExit('Configurer MISSION_DRIVE_FOLDER.')
        result = subprocess.run([sys.executable, str(Path(__file__).with_name('drive_import.py')), str(inbox)])
        # The importer writes the complete inventory before reporting unsupported
        # file types (exit 2). build() then requires every registered digest.
        if result.returncode not in (0, 2):
            raise SystemExit('Collecte interrompue. Dernière publication conservée.')
    stage(inbox, args.curated)
