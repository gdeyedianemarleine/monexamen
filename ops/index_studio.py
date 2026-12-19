"""Index reviewed teaching documents in the private studio. No public lesson approval."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import json
import hashlib
import os
import sqlite3
import subprocess
import re
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
import source_bank


def ocr(image, output):
    if output.exists():
        return
    proc = subprocess.run(['tesseract', str(image), 'stdout', '-l', 'fra'],
                          stdout=subprocess.PIPE,stderr=subprocess.DEVNULL, timeout=60,
                          env={**os.environ,'OMP_THREAD_LIMIT':'1'})
    if not proc.returncode:
        tmp=output.with_suffix('.tmp')
        tmp.write_bytes(proc.stdout)
        tmp.replace(output)


def sections(index):
    for r in json.loads((ROOT/'content/dpfc/epreuves.json').read_text()):
        for i,item in enumerate([r,*r.get('corrections',[])]):
            meta = index[item['url']]
            start=item['page']
            ends=[c['page']-1 for c in r.get('corrections',[]) if c['url']==r['url'] and c['page']>start]
            end=item.get('end', min(ends) if ends else start)
            yield dict(title=r['title'],level=r['exam'],series=r['series'],subject=r['subject'],
                       kind='Corrigé' if i else 'Sujet'),meta['id'],start,end
    for row in json.loads((ROOT/'content/dpfc/progression.json').read_text()):
        key=index[row['url'].split('#')[0]]['id']
        yield dict(title=row['competency']+' · '+', '.join(row['topics']), level=row['level'],
                   series=row['scope'],subject=row['subject'],kind='Cours'),key,row['page'],row['page']


def index_db(path, cache, pages, recognize=False):
    index=json.loads((ROOT/'mobile/assets/documents.json').read_text())
    docs=list(sections(index))
    texts={r['id']:(cache/(r['id']+'.txt')).read_text().split('\f') for r in index.values()}
    need={}
    for _,key,start,end in docs:
        for page in range(start,end+1):
            if len(texts[key][page-1].strip())<45:
                need[(key,page)]=cache/f'{key}-{page}.ocr'
    if recognize:
        with ThreadPoolExecutor(3) as workers:
            list(workers.map(lambda t:ocr(pages/t[0][0]/f'{t[0][1]}.jpg',t[1]),need.items()))
    if not path.resolve().parent.is_dir():
        path.resolve().parent.mkdir(mode=0o700,parents=True)
    db=sqlite3.connect(path)
    db.row_factory=sqlite3.Row
    saved=missing=0
    try:
        with db:
            source_bank.handle(db,{'action':'papers'},[],[])
            for info,key,start,end in docs:
                buf=[]
                for n in range(start,end+1):
                    o=need.get((key,n))
                    val=o.read_text() if o and o.exists() else texts[key][n-1]
                    val=re.sub(r'[\x00-\x08\x0b-\x1f]', ' ',val).strip()
                    if len(val)>=20:
                        buf.append(f'Page {n}'+(' · OCR à relire' if o else '')+'\n'+val)
                if not buf:
                    missing+=1
                    continue
                ref=f'Bibliothèque · {key[:12]} · p. {start} à {end} · À relire'
                identity=json.dumps([info,key,start,end],ensure_ascii=False,sort_keys=True)
                sid='doc:'+hashlib.sha256(identity.encode()).hexdigest()
                db.execute('''INSERT INTO teaching_sources VALUES(?,?,?,?,?,?,?,?,?)
                   ON CONFLICT(id) DO UPDATE SET text=excluded.text WHERE length(excluded.text)>length(teaching_sources.text)''',
                    (sid,info['title'][:180],info['subject'],info['level'],info['series'],info['kind'],ref,
                     '\n\n'.join(buf)[:200000],int(time.time())))
                saved+=1
        return dict(indexed=saved,empty=missing,ocrPages=len(need),
                    reviewedAutomatically=False)
    finally:
        db.close()


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('pages',type=Path)
    parser.add_argument('--database',type=Path,default=Path.home()/'.mission-studio/atelier.sqlite')
    parser.add_argument('--ocr',action='store_true')
    args=parser.parse_args()
    os.umask(0o077)
    print(index_db(args.database,args.cache,args.pages,args.ocr))
