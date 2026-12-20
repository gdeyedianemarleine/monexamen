"""Build a version-specific, non-authorizing evidence workbook for the public bank.

Run python -m ops.national_review OUTSIDE_DIRECTORY with Dart and openpyxl.
The companion approvals CSV is blank. This command never writes authorizations.
"""
from collections import Counter
from hashlib import sha256
import argparse
import csv
import json
from pathlib import Path
import subprocess
import tempfile
from urllib.parse import urlsplit

from approvals import digest, template
from .drive_sync import validate

ROOT = Path(__file__).resolve().parents[1]
TITLES = {'direct':'Direct', 'partiel':'Partiel', 'non_repere':'Non repéré'}


def read(path):
    return json.loads(path.read_bytes())


def load_bank():
    manifest = read(ROOT/'offline/bank-feed.json')
    key = manifest['sha256']
    payload = (ROOT/'offline'/(key+'.json')).read_bytes()
    if sha256(payload).hexdigest()!=key or len(payload)!=manifest['size']:
        raise ValueError('Lot incohérent')
    pack = json.loads(payload)
    validate(pack['workshops'])
    rows = pack['lessons'] + pack['workshops']['lessons']
    if len({r['id'] for r in rows})!=len(rows) or len({digest(r['content']) for r in rows})!=len(rows):
        raise ValueError('Doublon de document ou de version')
    return key,pack


def check_questions(doc):
    counts=Counter()
    for block in doc['blocks']:
        kind=block['type']
        if kind not in ('choice','gap'):
            continue
        data=block['data']
        if not data['text'].strip() or not data['feedback'].strip():
            raise ValueError('Énoncé ou explication absent')
        answer=data['answer']
        if kind=='choice':
            choices=[s.strip().casefold() for s in data['options']]
            if (type(answer)!=int or not 0<=answer<len(choices) or len(choices)<2
                    or '' in choices or len(set(choices))!=len(choices)):
                raise ValueError('QCM incohérent')
        elif not isinstance(answer,str) or not answer.strip():
            raise ValueError('Réponse courte invalide')
        counts[kind]+=1
    if not counts['choice']:
        raise ValueError('Quiz manquant')
    return counts


def audit_bank(pack,profiles):
    from . import dpfc_base, dpfc_workshops, transfer, scope406, reinforcement, official406, competences406
    ws=pack['workshops']['lessons']
    refs={**dpfc_base.audit(pack['lessons']), **dpfc_workshops.audit(ws)}
    rows=pack['lessons']+ws
    if set(refs)!={r['id'] for r in rows} or set(profiles)!=set(refs):
        raise ValueError('Références ou profils incomplets')
    supplements = {}
    for sheet in pack.get('sources', []):
        if sheet['title'].startswith('Renforcement · ') and sheet['kind'] == 'Exercice':
            for index, wid in enumerate(sheet['related']):
                if wid in supplements:
                    raise ValueError('Doublon de renforcement')
                quiz = sheet['quiz'][index]
                task = reinforcement.question(wid)['data']
                if quiz != [index, task['text'], task['options'],task['answer'],task['feedback']]:
                    raise ValueError('QCM de renforcement incohérent')
                supplements[wid] = sheet['title']
    records=[]
    for i,r in enumerate(rows):
        doc=r['content']
        if any(doc[field].lstrip().startswith(('=', '+', '-', '@')) for field in ('subject','level','title')):
            raise ValueError('Valeur incompatible avec le registre CSV')
        initial = reinforcement.original(r)
        ref = scope406.enrich(initial, refs[r['id']])
        ref = official406.enrich(initial, ref)
        ref = competences406.enrich(r, ref)
        status=ref['status']
        if status not in TITLES or not ref['topic'].strip():
            raise ValueError('Justification requise')
        urls=list(dict.fromkeys(ref['urls']))
        if any(urlsplit(u).scheme!='https' for u in urls):
            raise ValueError('Lien invalide')
        actual=profiles[r['id']]
        if not actual:
            raise ValueError('Aucun profil élève')
        tracks=set(ref.get('tracks',[]))
        missing=[s for s in actual if s!='3e' and s not in tracks]
        application = transfer.evidence(r) if i >= len(pack['lessons']) else None
        if application and urls and refs[r['id']]['status'] == 'partiel':
            ref = dict(ref, topic=ref['topic'] + ' Carte d’application corrigée — ' + application + '.')
            if status == 'partiel' and not missing:
                status = 'direct'
        if status=='direct' and (not urls or missing):
            status='partiel' if urls else 'non_repere'
        counts=check_questions(doc)
        extra = supplements.get(r['id'])
        if extra:
            counts['choice'] += 1
        elif initial is not r:
            extra = 'Cours • avant la synthèse'
        records.append(dict(id=r['id'],digest=digest(doc),type='Cours' if i<len(pack['lessons']) else 'Atelier',
                            level=doc['level'],subject=doc['subject'],title=doc['title'],status=status,
                            actual=actual,missing=missing,topic=ref['topic'],urls=urls,
                            placement=extra,choice=counts['choice'],gap=counts['gap']))
    return records


def workbook(key,records,path):
    from openpyxl import Workbook
    from openpyxl.styles import Font,PatternFill,Alignment
    from openpyxl.utils import get_column_letter
    book=Workbook()
    book.remove(book.active)

    def table(name,title,subtitle,widths,columns,rows):
        sheet=book.create_sheet(name)
        sheet.freeze_panes='C4'
        sheet.sheet_view.showGridLines=False
        sheet.sheet_properties.tabColor='236D72'
        sheet.print_title_rows='1:3'
        sheet.page_setup.orientation='landscape'
        sheet.page_setup.fitToWidth=1
        sheet.page_setup.fitToHeight=0
        sheet.sheet_properties.pageSetUpPr.fitToPage=True
        for i,width in enumerate(widths,1):
            sheet.column_dimensions[get_column_letter(i)].width=width
        for i,txt in enumerate((title,subtitle),1):
            sheet.merge_cells(start_row=i,end_row=i,start_column=1,end_column=len(columns))
            cell=sheet.cell(i,1,txt)
            cell.font=Font(size=15 if i==1 else 11,bold=True,color='FFFFFF')
            cell.fill=PatternFill('solid',fgColor='222449' if i==1 else '494492')
            cell.alignment=Alignment(vertical='center',indent=1,wrap_text=True)
            sheet.row_dimensions[i].height=36
        sheet.append(columns)
        for row in rows:
            sheet.append(row)
        for line in sheet.iter_rows(min_row=3):
            n=line[0].row
            height=36
            for c,w in zip(line,widths):
                text=str(c.value or '')
                if isinstance(c.value,str):
                    c.data_type='s'
                link=text.startswith('https://')
                if link:
                    c.hyperlink=text
                    c.value='Ouvrir la référence'
                fill='ECF1F8' if n%2==0 else 'FFFFFF'
                fill={'Direct':'CEEFE1','Partiel':'FFF0C1','Non repéré':'FCE0DA'}.get(text,fill)
                c.fill=PatternFill('solid',fgColor='176862' if n==3 else fill)
                c.font=Font(bold=n==3 or c.column==1,color='FFFFFF' if n==3 else '354EB8' if link else '212342',underline='single' if link else None)
                c.alignment=Alignment(vertical='center',indent=1,wrap_text=True)
                if not link:
                    height=max(height,18*(1+len(text)//max(1,int(.77*w)))+5)
            sheet.row_dimensions[n].height=min(390,height)
        sheet.auto_filter.ref=f'A3:{get_column_letter(len(columns))}{sheet.max_row}'
        return sheet

    groups=[('Total',records)]+[(t,[r for r in records if r['type']==t]) for t in ['Cours','Atelier']]
    groups.extend((s,[r for r in records if r['subject']==s]) for s in sorted({r['subject'] for r in records}))
    table('Bilan','MISSION   /   Progressions 2026–2027 et guides complémentaires',
          'Les sources incluent des programmes historiques. Les QCM incluent les fiches de renforcement. Aucun visa institutionnel n’est délivré par ce contrôle.',
          [38,14,16,16,18,16,18],['Périmètre','Activités','Direct','Partiel','Non repéré','QCM','Réponses courtes'],
          [[label,len(group),*[sum(x['status']==s for x in group) for s in TITLES],
            sum(x['choice'] for x in group),sum(x['gap'] for x in group)] for label,group in groups])
    cols=['Discipline','Activité','Type','Profil affiché','Rattachement','Séries sans preuve explicite','Justification et limites','Première référence','QCM','Exercices à trou','ID activité','SHA-256 du contenu']
    table('Correspondances',f'{len(records)} activités   /   Lot {key[:16]}',
          'La colonne des séries signale les écarts entre le filtre Android et les séries explicitement identifiées. Voir Sources pour les autres pages.',
          [27,43,13,21,18,24,69,24,10,14,27,37],cols,
          [[r['subject'],r['title'],r['type'],', '.join(r['actual']),TITLES[r['status']],', '.join(r['missing']),r['topic'],
            next(iter(r['urls']),''),r['choice'],r['gap'],r['id'],r['digest']] for r in records])
    table('Sources','Références par activité','Chaque ligne renvoie à une source consultée. Une source peut ne couvrir qu’une partie de l’activité.',
          [29,44,22,22,25,60],['Discipline','Titre','Portée','Page PDF','Document','Adresse complète'],
          [[r['subject'],r['title'],TITLES[r['status']],urlsplit(u).fragment.replace('page=',''),u,'URL  '+u]
           for r in records for u in r['urls']])
    from .reinforcement import TARGETS, catalogue
    review = []
    for item in records:
        key_id = item['id']
        if key_id not in TARGETS:
            continue
        task = catalogue()[key_id]
        review.append([item['subject'], item['title'], ', '.join(item['actual']),
                       TITLES[TARGETS[key_id][0]], TITLES[item['status']], item['placement'] or 'Version à contrôler',
                       task['text'], *task['options'], task['options'][task['answer']], task['feedback'],
                       item['topic'], next(iter(item['urls']), ''), key_id, digest(task)])
    table('Renforts 406','Relecture des 406 activités et corrigés',
          'Les références concernent la compétence visée. Une activité enrichie reste à relire. La colonne F indique où trouver la nouvelle question.',
          [25,35,24,16,16,34,52,26,26,26,28,52,58,23,34,40],
          ['Matière','Activité','Classe','Avant','Après','Emplacement','Question','Choix 1','Choix 2','Choix 3',
           'Réponse correcte','Correction','Justification','Source','Identifiant','SHA-256 du QCM'],sorted(review))
    original = read(ROOT/'content/dpfc/relecture505.json')
    with (ROOT/'content/dpfc/technical_review.csv').open(encoding='utf-8') as stream:
        checks = {row['Identifiant']:row['Vérification pédagogique proposée']
                  for row in csv.DictReader(stream, delimiter=';')}
    index = {r['id']:r for r in records}
    follow = []
    for key_id, old_status in original.items():
        item = index.get(key_id)
        if not item:
            follow.append(['', key_id, old_status, 'Absent', '', 'Vérifier le retrait ou le remplacement.', '', key_id])
            continue
        next_step = checks.get(key_id)
        if not next_step:
            if item['status'] == 'direct':
                next_step = 'Contrôler le corrigé puis demander la décision pédagogique.'
            elif item['missing']:
                next_step = 'Obtenir le référentiel pour ' + ', '.join(item['missing']) + ' et vérifier la compétence.'
            else:
                next_step = 'Vérifier la compétence du niveau et la portée de l’exercice avec un enseignant.'
        follow.append([item['subject'], item['title'], old_status, TITLES[item['status']],
                       ', '.join(item['actual']), next_step, item['topic'], key_id])
    table('Suivi des 505', 'Les 505 activités initialement en attente',
          'Les colonnes C et D comparent le premier relevé et le lot actuel par identifiant stable. Une nouvelle correspondance reste soumise à relecture.',
          [26,40,16,16,22,55,65,32],
          ['Discipline','Activité actuelle','Avant','Maintenant','Profil','Contrôle proposé','Justification','Identifiant'],
          sorted(follow))
    table('Décisions requises','Décisions réservées à l’autorité compétente',
          'Renseigner le registre CSV séparé après réception des décisions. Toute modification du contenu exige un nouveau contrôle.',
          [32,88],['Contrôle','Interprétation'],[
            ['Lot SHA-256',key],['Direct','Correspondance documentaire de la notion. Les solutions et la conformité pédagogique restent à relire.'],
            ['Partiel','Exercice d’appui ou portée incomplète. Revoir les séries et la compétence enseignée.'],
            ['Non repéré','Aucune correspondance suffisante dans les documents examinés. Obtenir le programme applicable au niveau et à la série.'],
            ['Correction','La vérification technique porte sur la présence du corrigé, la structure et les choix distincts. La justesse scientifique, linguistique ou didactique nécessite une relecture.'],
            ['Avis institutionnel','En attente. Aucun accord ne peut être déduit des couleurs ou du comptage.']])
    book.save(path)


def practice_page(pack, records, path):
    """Standalone teacher copy. Do not distribute missing or replaced questions."""
    from .reinforcement import TARGETS, BLOCK, question
    activities = []
    for item, row in zip(records, pack['lessons'] + pack['workshops']['lessons'], strict=True):
        key = item['id']
        if key not in TARGETS or not item['placement']:
            continue
        extra = dict(kind='choice', extra=True, **question(key)['data'])
        blocks = [dict(kind=b['type'], **b['data']) for b in row['content']['blocks'] if b['id'] != BLOCK]
        activities.append(dict(title=item['title'], subject=item['subject'], group=item['actual'],
                               old=TITLES[TARGETS[key][0]], now=TITLES[item['status']], topic=item['topic'],
                               where=item['placement'], urls=item['urls'], blocks=[extra, *blocks]))
    template_html = Path(__file__).with_name('atelier406.html').read_text(encoding='utf-8')
    payload = json.dumps(activities, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
    path.write_text(template_html.replace('__DATA__', payload), encoding='utf-8')


def run(out):
    key,pack=load_bank()
    with tempfile.TemporaryDirectory() as tmp:
        f=Path(tmp)/'profiles.json'
        subprocess.run(['dart','ops/report_classes.dart',str(f)],cwd=ROOT,check=True)
        records=audit_bank(pack,read(f))
    out.mkdir(exist_ok=False,parents=True)
    workbook(key,records,out/'MISSION-DPFC.xlsx')
    practice_page(pack,records,out/'Atelier-406.html')
    with (out/'Registre-visas.csv').open('w',encoding='utf-8-sig',newline='') as file:
        template([r['content'] for r in pack['lessons']+pack['workshops']['lessons']],file)
    print(Counter((r['type'],r['status']) for r in records))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination',type=Path)
    run(parser.parse_args().destination)
