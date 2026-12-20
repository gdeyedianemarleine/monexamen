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
from .drive_multi import generate_many
from .series_practice import supplement
from .feed_sources import source
from .bank_papers_feed import guides
from .drive_text import extract
from .drive_sources import SERIES, private, registry

ROOT = Path(__file__).resolve().parents[1]
FEED = ROOT / 'mobile/assets/workshops.json'
STATE = ROOT / 'offline/drive_sync.json'
# Increment to reconsider quarantined sources after changes to extraction or rules.
REVISION = 2


def fingerprint(*strings):
    return sha256(json.dumps(strings, ensure_ascii=False).encode()).hexdigest()


def validate(pack):
    """Mirror the on-device format before any remote write."""
    rows = pack['lessons']
    if pack.get('role') is not None or not 0 < len(rows) <= 5000:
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


def origin(item):
    return sha256((item['kind']+item['id']).encode()).hexdigest()[:24]


def lesson_ids(item):
    return item.get('lessons', [item['lesson']] if 'lesson' in item else [])


def identity(row):
    # A different order of options does not create a new pedagogical activity.
    c=row['content']
    quiz=c['blocks'][2]['data']
    gap=c['blocks'][3]['data']
    return fingerprint(c['level'], sorted(row['series']), c['subject'],
                       quiz['text'],quiz['options'][quiz['answer']],gap['text'],gap['answer'])


def revise(row):
    """Apply reviewed corrections before deriving identities or exporting cards."""
    from . import fix_bepc, fix_workshop_content, transfer
    return transfer.fix(fix_workshop_content.fix(fix_bepc.fix(row)))


def transform(inbox, records, state, pack, texts=None):
    """Reconcile membership. A Drive ID can now own several shared workshops."""
    if not records:
        raise ValueError('Inventaire vide')
    previous = state['items']
    existing = {r['id']:revise(r) for r in pack['lessons']}
    core_ids = state.get('core')
    if core_ids is None:
        managed = {k for v in previous.values() for k in lesson_ids(v)}
        core_ids = [k for k in existing if k not in managed]
    core = [existing[k] for k in core_ids]
    curated = {r['sha256']:r for r in registry()}
    excluded = set(state['baseline']) - curated.keys()
    results, added, report = {}, {}, {}
    identities = {identity(r):r['id'] for r in existing.values()}
    active = set()
    for key,row in sorted(records.items()):
        uid = fingerprint(key)
        old = previous.get(uid, {})
        status = row['status']
        info = {'signature': fingerprint(row['name'],row.get('version',''),str(REVISION))}
        if status == 'skipped':
            if old.get('signature') != info['signature']:
                raise ValueError('Version inconnue')
            info = old
        elif status == 'unavailable':
            info = dict(old, status='unavailable', signature='')
        elif status == 'review':
            digest = row['sha256']
            if not re.fullmatch('[a-f0-9]{64}',digest):
                raise ValueError('Empreinte invalide')
            if digest in excluded:
                info['status']='reserved'
            else:
                stage = 'extraction'
                try:
                    if digest in curated:
                        info['origin'] = origin(curated[digest])
                    if texts is not None and digest in texts:
                        text = texts[digest]
                    else:
                        path = inbox/'files'/(digest+Path(row['name']).suffix.lower())
                        if sha256(path.read_bytes()).hexdigest()!=digest:
                            raise ValueError('Empreinte différente')
                        text = extract(path)
                    stage = 'classification'
                    item = curated.get(digest)
                    if item:
                        level, series, subject = item['level'],item['series'],item['subject']
                    else:
                        level, series, subject = classify(row['name'],text)
                    stage = 'relecture'
                    batch = {}
                    for lesson in generate_many(text,level,series,subject,digest):
                        if (lesson['content']['level'], sorted(lesson['series']), lesson['content']['subject']) != (level, sorted(series), subject):
                            raise ValueError('Classe incorrecte')
                        lesson = revise(lesson)
                        signature = identity(lesson)
                        # Avoid a collision when a shared template targets different classes.
                        lid = identities.setdefault(signature,signature[:32])
                        batch[lid] = existing.get(lid) or added.get(lid) or dict(lesson,id=lid)
                    validate({'lessons':list(batch.values())})
                    source(list(batch.values()),digest,'',item)
                    info.update(status='published',lessons=list(batch),digest=digest)
                    added.update(batch)
                except (ValueError,OSError):
                    info['status']=stage
                    if stage=='extraction':
                        info=dict(old,status=stage,signature='')
        elif status=='unsupported':
            info['status']=status
        else:
            raise ValueError('État inconnu')
        if 'origin' in info:
            active.add(info['origin'])
        for lid in lesson_ids(info):
            if lid not in added:
                added[lid]=existing[lid]
        results[uid]=info
        report[row['name']]=info['status']
    (private(inbox)/'report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
    updated = dict(pack, lessons=core+[added[k] for k in sorted(added.keys()-set(core_ids))])
    validate(updated)
    removed = sorted({origin(r) for r in curated.values()}-active)
    return dict(state,items=results,core=core_ids,removed=removed),updated


def encoded(data):
    return (json.dumps(data,ensure_ascii=False,separators=(',',':'))+'\n').encode()


def presentation(pack):
    # Keep each sheet scoped to its source. Reuse an already available workshop
    # only when its exact questions already cover every series of that sheet.
    groups={}
    for row in pack['lessons']:
        k=identity(dict(row, series=[]))
        groups.setdefault(k,[]).append(row)
    aliases={}
    for group in groups.values():
        group.sort(key=lambda r:-len(r['series']))
        for row in group:
            match=next(r for r in group if set(row['series'])<=set(r['series']))
            if match['id']!=row['id']:
                aliases[row['id']]=dict(target=match['id'],series=row['series'])
    return dict(pack,lessons=[r for r in pack['lessons'] if r['id'] not in aliases]),aliases


def save_bank(state,pack,directory):
    """Content-addressed bank and tiny manifest. No raw files or Drive locations."""
    by_id = {r['id']:r for r in pack['lessons']}
    curated = {r['sha256']:r for r in registry()}
    sheets = {}
    client,aliases=presentation(pack)
    for info in state['items'].values():
        if not info.get('digest'):
            continue
        digest=info['digest']
        rows=[dict(by_id[aliases[k]['target']],series=by_id[k]['series']) if k in aliases
              else by_id[k] for k in lesson_ids(info)]
        sheet=source(rows,digest,'',curated.get(digest))
        sheet['related']=[aliases[k]['target'] if k in aliases else k for k in sheet['related']]
        if 'origin' in info:
            sheet['origin']=info['origin']
        else:
            # Copies of the same text may be assigned to different tracks.
            sheet['id']=fingerprint(digest,sheet['level'],sheet['series'],sheet['subject'])[:24]
        sheets[sheet['id']]=sheet
    for guide in guides():
        sheets[guide['id']]=guide
    base=json.loads((FEED.parent/'offline.json').read_bytes())['lessons']
    from . import reinforcement
    base = [reinforcement.course(row) for row in base]
    for extra in reinforcement.sheets(client['lessons']):
        if extra['id'] in sheets:
            raise ValueError('Collision de fiches')
        sheets[extra['id']] = extra
    data=encoded(dict(version=1,workshops=client,aliases=aliases,lessons=base,
                      removed=state['removed'],sources=[sheets[k] for k in sorted(sheets)]))
    if len(data)>24*1024*1024 or len(encoded(pack))>12*1024*1024:
        raise ValueError('Capacité de la banque atteinte')
    h=sha256(data).hexdigest()
    (directory/(h+'.json')).write_bytes(data)
    (directory/'bank-feed.json').write_bytes(encoded(dict(version=1,sha256=h,size=len(data))))
    print('Banque',len(sheets),'fiches',len(base),'cours',len(client['lessons']),'ateliers distincts',len(data),'octets')
    return client


def previous_pack(state_path,feed_path):
    manifest=state_path.with_name('bank-feed.json')
    if not manifest.exists():
        return json.loads(feed_path.read_bytes())
    h=json.loads(manifest.read_bytes())['sha256']
    if not re.fullmatch('[a-f0-9]{64}',h):
        raise ValueError('Manifeste incorrect')
    data=manifest.with_name(h+'.json').read_bytes()
    if sha256(data).hexdigest()!=h:
        raise ValueError('Banque incomplète')
    bundle=json.loads(data)
    pack=bundle['workshops']
    rows={r['id']:r for r in pack['lessons']}
    for key,ref in bundle.get('aliases',{}).items():
        pack['lessons'].append(dict(rows[ref['target']],id=key,series=ref['series']))
    return pack


def publish(updated,feed,state_path,feed_path):
    feed=save_bank(updated,feed,state_path.parent)
    legacy=encoded(feed)
    # Keep the existing 0.12 feed working even when the full bank grows beyond it.
    if len(legacy)<=2_000_000 and len(feed['lessons'])<=1500:
        feed_path.write_bytes(legacy)
    else:
        print('Flux 0.12 conservé à sa version précédente, limite atteinte.')
    state_path.write_text(json.dumps(updated,sort_keys=True,indent=1)+'\n')


def sync(folder,inbox,state_path=STATE,feed_path=FEED):
    state=json.loads(state_path.read_bytes())
    pack=previous_pack(state_path,feed_path)
    if state_path==STATE:
        state,pack=supplement(state,pack)

    def skip(key,name,version):
        return bool(version and state['items'].get(fingerprint(key),{}).get('signature') ==
                    fingerprint(name,version,str(REVISION)))

    snapshot=collect(folder,private(inbox),skip=skip)
    counts=Counter(r['status'] for r in snapshot.values())
    if counts['unavailable']>max(2,len(snapshot)//4):
        raise ValueError('Collecte incomplète')
    updated,feed=transform(inbox,snapshot,state,pack)
    publish(updated,feed,state_path,feed_path)
    print('Inventaire',len(snapshot),'Ateliers',len(feed['lessons']),
          dict(Counter(i['status'] for i in updated['items'].values())))


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--inbox',type=Path)
    args=cli.parse_args()
    os.umask(0o077)
    folder=os.environ.get('MISSION_DRIVE_FOLDER')
    if not folder:
        sys.exit('Configurer le secret MISSION_DRIVE_FOLDER.')
    try:
        with tempfile.TemporaryDirectory() as tmp:
            sync(folder,args.inbox or Path(tmp))
    except Exception as exc:
        sys.exit(f'Synchronisation interrompue ({type(exc).__name__}). Dernière diffusion conservée.')
