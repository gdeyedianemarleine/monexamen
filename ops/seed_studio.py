"""Load reviewed class materials into a private studio, including short text extracts."""
from contextlib import closing
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import server
import source_bank
import extension_lessons
import release_lessons
import tech_lessons
from approvals import digest


def chunks(text):
    text = re.sub(r'[\x00-\x08\x0b-\x1f]', ' ',text).strip()
    while text:
        boundary = len(text) if len(text)<=100000 else text.rfind('\n',60000,100000)
        if boundary < 0:
            boundary=100000
        yield text[:boundary]
        text=text[boundary:].strip()


def populate(db, catalogue, extracts, links):
    records=json.loads(catalogue.read_text())
    source_bank.handle(db,{'action':'papers'},[],[])
    docs=[doc for doc,_ in release_lessons.collection().values()]
    docs += [m['content'] for m in tech_lessons.collection()+extension_lessons.collection()]
    for doc in docs:
        server.validate(doc)
        db.execute("INSERT OR IGNORE INTO versions VALUES (?,1,1,'published',?,?)",
                   ('rev-'+digest(doc),json.dumps(doc,ensure_ascii=False),'Entraînement MISSION, sans visa institutionnel.'))
    counts = {}
    for item in records:
        key = item['id']
        if not re.fullmatch('[a-f0-9]{64}',key):
            raise ValueError('Identifiant de document invalide')
        parts=list(chunks((extracts/(key+'.txt')).read_text()))
        if not parts:
            raise ValueError('Texte absent pour '+item['title'])
        pairing=links.get(key)
        for i,text in enumerate(parts,1):
            sid='doc:'+hashlib.sha256((key+':'+str(i)).encode()).hexdigest()
            if db.execute('SELECT 1 FROM teaching_sources WHERE id=?',(sid,)).fetchone():
                continue
            title=item['title']+(f' · {i}/{len(parts)}' if len(parts)>1 else '')
            row=dict(title=title,subject=item['subject'],level=item['level'],kind=pairing['kind'] if pairing else item['kind'],
                     series='/'.join(item['series']) or '3e',text=text,
                     reference='Documents de classe · '+key[:12]+' · Vérifier le texte avec le document')
            data=source_bank.validated(row,server.CAT['subjects']+server.CAT['technicalSubjects'])
            db.execute('INSERT INTO teaching_sources VALUES(?,?,?,?,?,?,?,?,unixepoch())',
                       (sid,*(data[k] for k in ('title','subject','level','series','kind','reference','text'))))
            if pairing:
                db.execute('INSERT INTO source_archive VALUES(?,?,?,?,?,?)',
                           (sid,'classe-1','Documents de classe',title,key,pairing['pair']))
            source_bank.log(db,'save',[sid],text)
            counts[key]=i
    return len(docs),len(counts),sum(counts.values())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('catalogue',type=Path)
    parser.add_argument('extracts',type=Path)
    parser.add_argument('--pairs',type=Path)
    parser.add_argument('--database',type=Path,default=Path.home()/'.mission-studio/atelier.sqlite')
    args=parser.parse_args()
    if os.getenv('MISSION_LIVE')=='1':
        raise SystemExit('Utiliser une base locale.')
    os.umask(0o077)
    args.database.resolve().parent.mkdir(exist_ok=True,parents=True)
    server.DB=str(args.database)
    with closing(server.connect()) as db,db:
        print(populate(db,args.catalogue,args.extracts,json.loads(args.pairs.read_text()) if args.pairs else {}))
