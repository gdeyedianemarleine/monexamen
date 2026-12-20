"""Compile approved teaching rules from extracted Drive text. No OCR text is published."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import unicodedata
if __package__:
    from .workshop_cases import cases
else:
    from workshop_cases import cases

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'mobile/assets/workshops.json'
TRACKS = set('A A1 A2 B C D E F F1 F2 F3 F4 G1 G2 GC2'.split())
PC = 'Physique-Chimie'
MATH = 'Mathématiques'
BEPC = 'BEPC'
BAC = 'BAC'


def plain(s):
    return re.sub('[^a-z0-9]+',' ',unicodedata.normalize('NFKD',s.lower()).encode('ascii','ignore').decode())


def digest(s):
    return hashlib.sha256(s.encode()).hexdigest()


def block(kind, text, **kw):
    return dict(type=kind, id=kind, schema=1, settings={'points':1} if kind in ('gap','choice') else {}, data=dict(text=text, **kw), alt='')


def measurements(sources):
    """Use real magnitudes, never verbatim OCR assertions or personal information."""
    units = {'kg':('g',1000),'km':('m',1000),'kW':('W',1000),'kHz':('Hz',1000),
             'mL':('µL',1000),'mA':('µA',1000),'ms':('µs',1000),'cm':('mm',10),
             'mV':('µV',1000),'g':('mg',1000)}
    values=defaultdict(lambda:defaultdict(set))
    for item in sources:
        if item['subject']!=PC: continue
        for value,unit in re.findall(r'(?<![\w,.])([1-9][0-9]{0,2})[ \xa0]*(kg|km|kW|kHz|mL|mA|ms|cm|mV|g)\b',item['text']):
            if item['level']==BEPC and unit not in ('kg','km','kW','cm','g'):continue
            values[(item['level'],unit)][int(value)].add(item['id'])
    for (level,unit),numbers in sorted(values.items()):
        if len(numbers)<3: continue
        dst,factor=units[unit]
        a,b,c=sorted(numbers,key=lambda n:(-len(numbers[n]),n))[:3]
        # Only include a series for which all three measurements occur.
        series=None
        for n in (a,b,c):
            tracks={track for row in sources if row['id'] in numbers[n] for track in row['series']}
            series=tracks if series is None else series & tracks
        if level==BAC and not series: continue
        yield [level,PC,'',f'Conversions de {unit} en {dst}',
               f'Pour convertir des {unit} en {dst}, multiplie par {factor}. Pour revenir en {unit}, divise par {factor}.',
               f'{a} {unit} = {a} × {factor} {dst} = {a*factor} {dst}.',
               f'Combien valent {b} {unit} en {dst} ?',str(b*factor),str(b),str(b*factor*10),
               f'{b} × {factor} = {b*factor}. La valeur numérique augmente quand on utilise une unité plus petite.',
               f'Convertis {c*factor} {dst} en {unit}. Écris uniquement le nombre.',str(c),f'{c*factor} ÷ {factor} = {c}.'],[dict(series=sorted(series))]


def compile_rows(sources):
    rules = [line.split('|') for name in ('workshops','workshop_other') for line in (ROOT/f'content/{name}.txt').read_text().splitlines() if line and not line.startswith('#')]
    groups = defaultdict(list)
    report = {}
    for item in sources:
        text = ' '+plain(item['text'])+' '
        level = item['level']
        series = item['series']
        if not (level==BEPC and series==[] or level==BAC and series and set(series)<=TRACKS):
            raise ValueError('Classe non reconnue')
        hits = []
        for i,rule in enumerate(rules):
            lv,subject,keywords,*_ = rule
            if level!=lv or item['subject']!=subject:
                continue
            match=re.search(r'\b(?:'+keywords.replace(';','|')+r')',text)
            if not match:
                continue
            hits.append(rule[3])
            groups[i].append(item)
        report[item['id']]=hits
    seen={}
    for item in sources:
        for fields in cases(item):
            title=fields[0]
            if title in seen and rules[seen[title]][3:] != fields:
                title += ' · ' + digest(fields[1])[:6]
                fields[0] = title
            report[item['id']].append(title)
            if title not in seen:
                seen[title]=len(rules)
                rules.append([item['level'],item['subject'],'',*fields])
            groups[seen[title]].append(item)
    for rule,items in measurements(sources):
        groups[len(rules)]=items
        rules.append(rule)
    out=[]
    for i,items in sorted(groups.items()):
        level,subject,keywords,title,concept,example,prompt,correct,b,c,feedback,gap,answer,reason=rules[i]
        if len({correct,b,c})!=3: raise ValueError(title)
        key=digest(level+subject+title)[:32]
        options=[correct,b,c]
        offset=int(key[:6],16)%3
        options=options[offset:]+options[:offset]
        blocks=[block('text',concept),block('card','Comment appliquer cette notion ?',answer=example),
                block('choice',prompt,options=options,answer=options.index(correct),feedback=feedback),
                block('gap',gap,answer=answer,feedback=reason),block('summary',concept)]
        series=sorted({t for item in items for t in item['series']})
        doc=dict(title=title,subject=subject,skill=prompt,level=level,schema=1,blocks=blocks,source='Atelier MISSION')
        out.append(dict(id=key,series=series,version=int(digest(json.dumps(doc))[:7],16),content=doc))
    if len(report)!=len(sources) or not sources: raise ValueError('Sources absentes ou dupliquées')
    return dict(role=None,lessons=out),report


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('sources',type=Path)
    p.add_argument('--output',type=Path,default=OUT)
    p.add_argument('--report',type=Path)
    args=p.parse_args()
    inputs=json.loads(args.sources.read_bytes())
    pack,report=compile_rows(inputs)
    if args.report: args.report.write_text(json.dumps(report,ensure_ascii=False,indent=2))
    missing=[n for n,r in enumerate(inputs) if not report[r['id']]]
    print(len(pack['lessons']),'ateliers,',len(inputs),'supports, sans correspondance',missing)
    if missing: raise SystemExit('Compléter les règles avant diffusion.')
    args.output.write_text(json.dumps(pack,ensure_ascii=False,indent=1)+'\n')
