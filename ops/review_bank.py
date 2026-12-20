"""Teacher workbook for the live feed. Run at repo root with Dart and openpyxl."""
import json,collections
import argparse
import tempfile
import subprocess
from pathlib import Path
import openpyxl as xl
from openpyxl.styles import Font,PatternFill,Alignment
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter as col

j=lambda f:json.loads(Path(f).read_bytes())
manifest=j('offline/bank-feed.json')
p=j('offline/'+manifest['sha256']+'.json')
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('output',type=Path)
output=parser.parse_args().output
if output.exists():
    raise FileExistsError(output)
with tempfile.TemporaryDirectory() as tmp:
    target=Path(tmp)/'classes.json'
    subprocess.run(['dart','ops/report_classes.dart',str(target)],check=True)
    actual=j(target)
ws=p['workshops']['lessons']
lessons=p['lessons']
allrows=lessons+ws
assert len(actual)==len(allrows) and all(actual.values())
lookup={r['id']:r for r in ws}
used=collections.Counter()
for item in p['sources']:
 for k in item['related']:
  r=lookup[k]
  assert item['level']==r['content']['level'] and item['subject']==r['content']['subject'] and set(item['series'])<=set(r['series'])
  used[k]+=1
book=xl.Workbook()
book.remove(book.active)
def sheet(name,title,help,fields,widths,rows,decision=False):
 s=book.create_sheet(name)
 s.sheet_view.showGridLines=False
 s.sheet_properties.pageSetUpPr.fitToPage=True
 s.page_setup.orientation='landscape'
 s.page_setup.fitToWidth=1
 s.page_setup.fitToHeight=0
 s.print_title_rows='1:3'
 s.sheet_properties.tabColor='5945BC'
 s.freeze_panes='C4'
 if decision:fields+=['Avis pédagogique','Observations'];widths+=[22,45]
 n=len(fields)
 for i,w in enumerate(widths,1):s.column_dimensions[col(i)].width=w
 for i,txt,sz,clr in [(1,title,16,'25234B'),(2,help,11,'5340A8')]:
  s.merge_cells(start_row=i,end_row=i,start_column=1,end_column=n)
  c=s.cell(i,1,txt);c.font=Font(name='Calibri',size=sz,bold=True,color='FFFFFF')
  c.fill=PatternFill('solid',fgColor=clr);c.alignment=Alignment(vertical='center',indent=1,wrap_text=True)
  s.row_dimensions[i].height=35
 s.append(fields)
 s.row_dimensions[3].height=36
 for cell in s[3]:
  cell.fill=PatternFill('solid',fgColor='116760')
  cell.font=Font(bold=True,color='FFFFFF')
  cell.alignment=Alignment(vertical='center',wrap_text=True,indent=1)
 for i,row in enumerate(rows,4):
  if decision:row+=['À examiner','']
  s.append(row)
  lines=1
  for c,w in zip(s[i],widths):
   if isinstance(c.value,str):
    c.data_type='s'
    lines=max(lines,sum(1+len(t)//max(1,int(w*.84)) for t in c.value.splitlines()))
   c.fill=PatternFill('solid',fgColor=('FFF3D9' if decision and c.column>=n-1 else 'F1F3FA' if i%2==0 else 'FFFFFF'))
   c.font=Font(size=11,color='25234B',bold=c.column==1)
   c.alignment=Alignment(wrap_text=True,vertical='center',indent=1)
  s.row_dimensions[i].height=min(390,max(27,lines*16+6))
 s.auto_filter.ref='A3:'+col(n)+str(s.max_row)
 if decision:
  dv=DataValidation(type='list',formula1='"À examiner,À corriger,Accepté,Retiré"',allow_blank=False)
  dv.showErrorMessage=True
  s.add_data_validation(dv)
  dv.add(f'{col(n-1)}4:{col(n-1)}{s.max_row}')
 return s
tracks=['3e','A','A1','A2','B','C','D','E','F','F1','F2','F3','F4','G1','G2','GC2']
on=lambda l,t:[r for r in l if t in actual[r['id']]]
sheet('Parcours',f"MISSION   /   Banque      •      {len(allrows)} activités et {len(p['sources'])} fiches",'Les nombres suivent le filtre de l’application. Une activité commune peut apparaître dans plusieurs séries. Les avis restent à renseigner par les enseignants.', ['Classe','Cours de base','Ateliers','Total visible','Matières visibles','Fiches hors annales','Annales BEPC','Quiz et exercices des ateliers'],[16,18,16,17,20,17,19,23],[[t,len(on(lessons,t)),len(on(ws,t)),len(on(allrows,t)),len(set(r['content']['subject'] for r in on(allrows,t))),sum((t in (r['series'] or ['3e'])) and r['kind']!='Annale' for r in p['sources']),sum(r['kind']=='Annale' for r in p['sources']) if t=='3e' else 0,2*len(on(ws,t))]for t in tracks])
mat=sorted(set(r['content']['subject']for r in allrows))
sheet('Matières','Couverture des matières par classe','Chaque cellule compte les cours et ateliers accessibles. Un zéro signale une absence de contenu, sans conclure que la matière est obligatoire.', ['Matière']+tracks,[40]+[9]*len(tracks),[[m]+[sum(r['content']['subject']==m for r in on(allrows,t)) for t in tracks]for m in mat])
rows=[]
for r in ws:
 c=r['content']; intro,card,q,g,summary=[b['data']for b in c['blocks']]
 assert len(set(q['options']))==3 and q['answer'] in range(3) and g['answer'].strip()
 rows.append([c['subject'],', '.join(actual[r['id']]),c['title'],intro['text'],card['text'],card['answer'],q['text'],'\n'.join(q['options']),q['options'][q['answer']],q['feedback'],g['text'],g['answer'],g['feedback'],used[r['id']]])
sheet('Ateliers',f'{len(ws)} ateliers   /   Vérification des réponses','Contrôler la pertinence de la notion, les choix proposés, la réponse attendue et les explications. Les vérifications techniques ne valent pas validation pédagogique.', ['Matière','Classe','Titre','Notion','Carte','Réponse carte','Quiz','Choix','Bonne réponse','Explication','Exercice','Réponse','Correction','Supports associés'],[24,20,35,52,38,45,46,29,24,46,48,22,42,16],rows,True)
sheet('Fiches',f"{len(p['sources'])} fiches pédagogiques",f'Les {sum(used.values())} associations aux ateliers sont vérifiées par niveau, série et matière. La fiche de méthode des annales complète la transcription locale.', ['Matière','Classe','Type','Année','Intitulé','Ateliers associés','Contenu synchronisé'],[25,20,16,13,50,17,62],[[r['subject'],', '.join(r['series'] or ['3e']),r['kind'],r['year'],r['title'],len(r['related']),'\n'.join(v[0]for v in r['sections'])]for r in p['sources']],True)
sheet('Cours',f'{len(lessons)} cours de base','Les indications du catalogue sont fournies pour faciliter la relecture. Une référence documentaire ne constitue pas un visa de publication.', ['Matière','Classe','Titre','Compétence','Repérage','Sujet de référence'],[26,29,42,55,22,55],[[r['content']['subject'],', '.join(actual[r['id']]),r['content']['title'],r['content']['skill'],r['ref'].get('status',''),r['ref'].get('topic','')]for r in lessons],True)
out=output
book.save(out)
print([(s.title,s.max_row-3)for s in xl.load_workbook(out)],sum(used.values()))
