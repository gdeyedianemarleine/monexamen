"""Build the private SQLite studio and the level-scoped Flutter text index."""
import argparse
from collections import Counter
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import sqlite3
import tempfile
import unicodedata

if __package__:
    from .workshops import compile_rows, TRACKS
else:
    from workshops import compile_rows, TRACKS

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT/'mobile/assets'
MARK='MISSION BEPC & BAC'
HEADER=re.compile(r"^(?:exercice|activité|activite|leçon|lecon|chapitre|problème|partie|situation d['’]apprentissage|situation d['’]évaluation|devoir|évaluation|interrogation|corrigé|correction|application|thème|sujet)\b.{0,80}$",re.I)
CONTACT=re.compile(r"(?i)(?:[\w.+-]+\s*@\s*[\w.-]+\.[a-z]{2,}|(?:https?://|www\.)\S+|(?<!\d)(?:\+?225[ .-]?)?(?:0[157]|27)(?:[ .-]?\d{2}){4}(?!\d)|(?:tél(?:éphone)?|tel|contact|whatsapp|matricule|nom et prénoms?)\s*[:.]\s*[^\n]{0,110})")
TERMS=set("""énergie masse puissance force poids densité mouvement travail vitesse pression résistance accélération tension courant lentille vergence trajectoire fréquence intensité équilibre volume période gravitation pesanteur conducteurs circuit mécanique chimique électrique magnétique accéléré accélérée rectiligne uniforme parallèle gravitationnelle verticale horizontale réaction oxydation réduction électrolyse proton atome molécule solution molécules énergie électronique température dilution concentration quantité molaire alcool acide dioxygène dihydrogène chaleur carbone lumière optique image réelle convergente divergente triangle rectangle cercle sommet distance longueur aire rayon diamètre hauteur vecteur droite milieu point dérivée primitive fonction intégrale équation limite continuité probabilité variance moyenne médiane carré racine coefficient logarithme exponentielle suite arithmétique géométrique polynôme matrice produit proportionnelle tangente asymptote intervalle nombre rapport complexe ensemble événement image dérivable réseau ordinateur logiciel internet données binaire serveur population colonisation décolonisation territoire indépendance développement commerce agriculture industrie reproduction organisme cellule fécondation transmission prévention climat ressources histoire géographie économie société croissance conséquence personnage narrateur saison adjectif pronom verbe complément phrase poésie auteur texte argument sujet liberté culture travail""".split())


def packed(obj):
    return json.dumps(obj,ensure_ascii=False,separators=(',',':'))


def plain(text):
    return ''.join(c for c in unicodedata.normalize('NFD',text.lower()) if not unicodedata.combining(c))


def sanitize(raw):
    text=CONTACT.sub(' […] ', raw.replace('\f','\n\n'))
    return '\n'.join(' '.join(ch for ch in line.split() if ch.isprintable())
                     for line in text.splitlines() if line.strip())


def split(text):
    name=''
    lines=[]
    for line in text.splitlines():
        header=HEADER.match(line)
        if lines and (header or sum(map(len,lines))+len(line)>1450):
            yield name,'\n'.join(lines)
            lines=[]
        if header:
            name=line
        while len(line)>1600:
            i=line.rfind(' ',0,1550)
            if i<400: i=1500
            yield name,line[:i]
            line=line[i:].strip()
        if line: lines.append(line)
    if lines: yield name,'\n'.join(lines)


def questions(parts):
    """Exact recall only. Do not infer answers to extracted exam questions."""
    found={}
    for i,(_,body) in enumerate(parts):
        for s in re.split(r'(?<=[.!?])\s+|\n',body):
            if not 48<=len(s)<=190 or not s[0].isupper() or ";" in s or not s.endswith(('.','?')) or '…' in s:continue
            if sum(c.isalpha() for c in s)<.68*len(s) or re.search(r'[@_|💬]|\d{4,}',s):continue
            for m in re.finditer(r'\b[^\W\d_]{5,}\b',s):
                word=m[0].lower()
                if word in TERMS and word not in found and s.lower().count(word)==1:
                    found[word]=(i,s[:m.start()]+'____'+s[m.end():],s)
                    break
    keys=list(found)
    out=[]
    if len(keys)>=3:
        for i,w in enumerate(keys[:28]):
            section,prompt,original=found[w]
            choices=[w,keys[(i+1)%len(keys)],keys[(i+2)%len(keys)]]
            pos=int(sha256(original.encode()).hexdigest()[:4],16)%3
            choices.insert(pos,choices.pop(0))
            out.append([section,prompt,choices,pos,original])
    return out


def metadata(row):
    year=str(row.get('year') or '')
    if not year and row['kind'] in ('Devoir','Corrigé'):
        date=re.search(r'\b(20\d\d)\b',row['title'])
        if date and 'édition' not in row['title']: year=date[1]
    if not re.fullmatch(r'(?:19|20)\d\d',year): year=''
    level=row['level']
    if not (level=='BEPC' and row['series']==[] or level=='BAC' and row['series'] and set(row['series'])<=TRACKS):
        raise ValueError('Classe invalide')
    return dict(id=sha256((row['kind']+row['id']).encode()).hexdigest()[:24],
                title=row['title'],level=level,series=row['series'],year=year,
                subject=row['subject'],kind=row['kind'])


def build(src,extra,papers,folder,database,dest,inventory=None,supplement=None):
    if database.resolve().is_relative_to(ROOT): raise ValueError('Base privée hors dépôt')
    database.parent.mkdir(exist_ok=True,parents=True)
    dest.mkdir(exist_ok=True,parents=True)
    _,links=compile_rows(src)
    index=[]
    count=Counter()
    raw_paths={p.stem:p for p in folder.glob('*') if p.is_file()}
    with tempfile.TemporaryDirectory(dir=database.parent) as temp:
        path=Path(temp)/'studio.sqlite3'
        db=sqlite3.connect(path)
        db.executescript('''
        CREATE TABLE originals(sha256 TEXT PRIMARY KEY, format TEXT, data BLOB NOT NULL);
        CREATE TABLE inventory(drive_id TEXT PRIMARY KEY,name TEXT,sha256 TEXT REFERENCES originals,bytes INTEGER,status TEXT);
        CREATE TABLE ocr_review(sha256 TEXT REFERENCES originals,page INTEGER,status TEXT,transcript TEXT,PRIMARY KEY(sha256,page));
        CREATE TABLE sources(id TEXT PRIMARY KEY, title TEXT NOT NULL, level TEXT,series TEXT,subject TEXT,year TEXT,kind TEXT,sha256 TEXT,raw_text TEXT NOT NULL,visible INTEGER,watermark TEXT);
        CREATE INDEX subjects ON sources(level,year,subject,kind);
        CREATE TABLE sections(source_id TEXT REFERENCES sources, ordinal INTEGER, heading TEXT, body TEXT, PRIMARY KEY(source_id,ordinal));
        CREATE VIRTUAL TABLE search USING fts5(source_id UNINDEXED,ordinal UNINDEXED,heading,body,tokenize='unicode61 remove_diacritics 2');
        CREATE TABLE quizzes(source_id TEXT REFERENCES sources,ordinal INTEGER, prompt TEXT, options TEXT, answer INTEGER, feedback TEXT);
        CREATE TABLE lessons(id TEXT PRIMARY KEY,title TEXT,level TEXT,subject TEXT,content TEXT);
        CREATE TABLE related(source_id TEXT REFERENCES sources,lesson_id TEXT REFERENCES lessons,PRIMARY KEY(source_id,lesson_id));
        CREATE TABLE exams(id INTEGER PRIMARY KEY,exam TEXT,year TEXT,subject TEXT,title TEXT,series TEXT,kind TEXT,metadata TEXT);
        CREATE INDEX sessions ON exams(exam,year,subject);
        ''')
        catalog={}
        for name in ('offline','workshops'):
            for lesson in json.loads((ASSETS/(name+'.json')).read_bytes())['lessons']:
                d=lesson['content']
                if name=='workshops': catalog[(d['level'],d['subject'],d['title'])]=lesson['id']
                db.execute('INSERT INTO lessons VALUES(?,?,?,?,?)',(lesson['id'],d['title'],d['level'],d['subject'],packed(lesson)))
        for name in ('epreuves','annales_g'):
            for d in json.loads((ASSETS/(name+'.json')).read_bytes()):
                db.execute('INSERT INTO exams VALUES(NULL,?,?,?,?,?,?,?)',(*[d.get(k) for k in ('exam','year','subject','title','series','kind')],packed(d)))
        for row in src+extra+papers:
            digest=row['sha256']
            if row['kind']!='Annale':
                f=raw_paths[digest]
                data=f.read_bytes()
                if sha256(data).hexdigest()!=digest: raise ValueError('Empreinte invalide')
                db.execute('INSERT INTO originals VALUES(?,?,?)',(digest,f.suffix,data))
            visible='level' in row
            meta=metadata(row) if visible else dict(id=row['id'],title=row['title'],kind=row['kind'])
            key=meta['id']
            db.execute('INSERT INTO sources VALUES(?,?,?,?,?,?,?,?,?,?,?)',(key,meta['title'],meta.get('level'),packed(meta.get('series',[])),meta.get('subject'),meta.get('year'),meta['kind'],digest,row['text'],int(visible),MARK))
            parts=list(split(sanitize(row['text'])))
            if not parts: raise ValueError('Source vide '+key)
            chunks=[(key,i,h,b) for i,(h,b) in enumerate(parts)]
            db.executemany('INSERT INTO sections VALUES(?,?,?,?)',chunks)
            db.executemany('INSERT INTO search VALUES(?,?,?,?)',chunks)
            if not visible:continue
            quiz=questions(parts)
            related=sorted({catalog[(row['level'],row['subject'],t)] for t in links.get(row['id'],[]) if (row['level'],row['subject'],t) in catalog})
            db.executemany('INSERT INTO related VALUES(?,?)',[(key,k) for k in related])
            db.executemany('INSERT INTO quizzes VALUES(?,?,?,?,?,?)',[(key,i,q,packed(o),a,f) for i,q,o,a,f in quiz])
            meta.update(count=len(parts),questions=len(quiz),related=related)
            index.append(meta)
            (dest/(key+'.json')).write_text(packed(dict(watermark=MARK,id=key,sections=parts,quiz=quiz)))
            count.update(sources=1,sections=len(parts),questions=len(quiz),linked=len(related))
        if inventory:
            seen=set()
            for key,row in json.loads(inventory.read_bytes()).items():
                digest=row.get('sha256')
                status=('duplicate' if digest in seen else 'indexed') if digest else row['status']
                db.execute('INSERT INTO inventory VALUES(?,?,?,?,?)',(key,row['name'],digest,row.get('bytes'),status))
                seen.add(digest)
        if supplement:
            for row in json.loads(supplement.read_bytes()):
                db.execute('INSERT INTO ocr_review VALUES(?,?,?,?)',(row['id'],row['page'],row['status'],row['text']))
        db.commit()
        assert db.execute('PRAGMA integrity_check').fetchone()==('ok',)
        assert not db.execute('PRAGMA foreign_key_check').fetchall()
        db.close()
        path.replace(database)
    (dest/'index.json').write_text(packed(dict(watermark=MARK,sources=index)))
    print(count)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    for field in ('sources','extra','papers','files','database','dest'):cli.add_argument(field,type=Path)
    cli.add_argument('--inventory',type=Path)
    cli.add_argument('--supplement',type=Path)
    args=cli.parse_args()
    os.umask(0o077)
    build(*(json.loads(f.read_bytes()) for f in (args.sources,args.extra,args.papers)),args.files,args.database,args.dest,args.inventory,args.supplement)
