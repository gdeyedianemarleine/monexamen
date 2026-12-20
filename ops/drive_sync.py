"""Build a bounded workshop feed for already-installed MISSION clients."""
import argparse
from collections import Counter
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import sys
import tempfile

from .drive_delta import collect
from .drive_class import classify
from .drive_lesson import generate
from .drive_text import extract
from .drive_sources import SERIES, private, registry

ROOT = Path(__file__).resolve().parents[1]
FEED = ROOT / 'mobile/assets/workshops.json'
STATE = ROOT / 'offline/drive_sync.json'
# Increment to reconsider quarantined sources after changes to extraction or rules.
REVISION = 1


def fingerprint(*strings):
    return sha256(json.dumps(strings, ensure_ascii=False).encode()).hexdigest()


def validate(pack):
    """Mirror the on-device format before any remote write."""
    rows = pack['lessons']
    if pack.get('role') is not None or not 0 < len(rows) <= 1500:
        raise ValueError('Nombre de leçons incompatible')
    seen = set()

    def label(v):
        if not isinstance(v, str) or not v.strip() or len(v.encode('utf-16-le')) > 3200 or re.search(r'https?://|www\.|@', v, re.I):
            raise ValueError('Champ non publiable')

    for row in rows:
        key, doc, series = row['id'], row['content'], row['series']
        if (not re.fullmatch('[a-f0-9]{32}', key) or key in seen or 'ref' in row
                or type(row['version']) is not int or doc['schema'] != 1 or not isinstance(series, list)
                or not (doc['level']=='BEPC' and not series or doc['level']=='BAC' and series and set(series)<=SERIES)):
            raise ValueError('Classe ou identifiant incompatible')
        seen.add(key)
        for field in ('title','subject','skill'):
            label(doc[field])
        if [b['type'] for b in doc['blocks']] != ['text','card','choice','gap','summary']:
            raise ValueError('Blocs incomplets')
        for block in doc['blocks']:
            typ, data = block['type'], block['data']
            quiz = typ in ('choice','gap')
            if (block['schema'] != 1 or block['id'] != typ or block['alt'] != ''
                    or block['settings'].get('points') != (1 if quiz else None)):
                raise ValueError('Bloc incompatible')
            label(data['text'])
            if quiz:
                label(data['feedback'])
            if typ in ('gap','card'):
                label(data['answer'])
            if typ == 'choice':
                options = data['options']
                if len(options)!=3 or len(set(options))!=3 or type(data['answer']) is not int or not 0<=data['answer']<3:
                    raise ValueError('Choix invalides')
                for value in options:
                    label(value)


def transform(inbox, records, state, pack):
    if not records:
        raise ValueError('Inventaire vide')
    previous = state['items']
    existing = {r['id']:r for r in pack['lessons']}
    managed = {v['lesson'] for v in previous.values() if 'lesson' in v}
    if managed - existing.keys():
        raise ValueError('Index désynchronisé')
    core = [r for r in pack['lessons'] if r['id'] not in managed]
    baseline = set(state['baseline'])
    curated = {r['sha256']:r for r in registry()}
    results, added, report = {}, {}, {}
    for key, row in sorted(records.items()):
        uid = fingerprint(key)
        old = previous.get(uid, {})
        status = row['status']
        info = {'signature': fingerprint(row['name'],row.get('version',''),str(REVISION))}
        if status == 'skipped':
            if old.get('signature') != info['signature']:
                raise ValueError('Version inconnue')
            info = old
        elif status == 'unavailable':
            # Retry on the next run without silently deleting a published lesson.
            info = dict(old, status='unavailable', signature='')
        elif status == 'review':
            digest = row['sha256']
            if not re.fullmatch('[a-f0-9]{64}',digest):
                raise ValueError('Empreinte invalide')
            if digest in baseline:
                info['status']='initial'
            else:
                stage='extraction'
                try:
                    path = inbox/'files'/(digest+Path(row['name']).suffix.lower())
                    if sha256(path.read_bytes()).hexdigest() != digest:
                        raise ValueError('Empreinte différente')
                    text = extract(path)
                    stage='classification'
                    if digest in curated:
                        item = curated[digest]
                        level, series, subject = item['level'],item['series'],item['subject']
                    else:
                        level, series, subject = classify(row['name'], text)
                    stage='relecture'
                    lesson = generate(text, level, series, subject, digest)
                    validate({'lessons':[lesson]})
                    if (lesson['content']['level'],lesson['series'],lesson['content']['subject']) != (level,sorted(series),subject):
                        raise ValueError('Classe incorrecte')
                    lesson_id=lesson['id']
                    if lesson_id in existing and lesson_id not in managed:
                        raise ValueError('Conflit avec le catalogue initial')
                    added[lesson_id]=lesson
                    info.update(status='published',lesson=lesson_id)
                except (ValueError, OSError):
                    info['status']=stage
                    if stage=='extraction':
                        info['signature']=''
        elif status=='unsupported':
            info['status']=status
        else:
            raise ValueError('État inconnu')
        if 'lesson' in info and info['lesson'] not in added:
            added[info['lesson']]=existing[info['lesson']]
        results[uid]=info
        report[row['name']]=info['status']
    (private(inbox)/'report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
    new_pack = dict(pack,lessons=core+[added[k] for k in sorted(added)])
    validate(new_pack)
    return dict(state,items=results),new_pack


def sync(folder, inbox, state_path=STATE, feed_path=FEED):
    state = json.loads(state_path.read_bytes())
    pack = json.loads(feed_path.read_bytes())

    def skip(key,name,version):
        return bool(version and state['items'].get(fingerprint(key),{}).get('signature') ==
                    fingerprint(name,version,str(REVISION)))

    snapshot = collect(folder, private(inbox), skip=skip)
    counts = Counter(r['status'] for r in snapshot.values())
    if counts['unavailable'] > max(2, len(snapshot)//4):
        raise ValueError('Collecte incomplète')
    updated, feed = transform(inbox,snapshot,state,pack)
    payload = (json.dumps(feed,ensure_ascii=False,separators=(',',':'))+'\n').encode()
    if len(payload)>2_000_000:
        raise ValueError('Limite de 2 Mo du client atteinte')
    if feed != pack:
        feed_path.write_bytes(payload)
    if updated != state:
        state_path.write_text(json.dumps(updated,sort_keys=True,indent=1)+'\n')
    print('Inventaire', len(snapshot), 'Ateliers', len(feed['lessons']),
          dict(Counter(i['status'] for i in updated['items'].values())))


if __name__ == '__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--inbox', type=Path)
    args=cli.parse_args()
    os.umask(0o077)
    folder=os.environ.get('MISSION_DRIVE_FOLDER')
    if not folder:
        sys.exit('Configurer le secret MISSION_DRIVE_FOLDER.')
    try:
        with tempfile.TemporaryDirectory() as tmp:
            sync(folder,args.inbox or Path(tmp))
    except Exception as exc:
        # Never include Drive paths, OCR fragments, or download URLs in public logs.
        sys.exit(f'Synchronisation interrompue ({type(exc).__name__}). Dernière diffusion conservée.')
