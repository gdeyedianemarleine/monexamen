import json
import unittest
from ops.drive_sources import registry
from ops.workshops import OUT, compile_rows


class WorkshopTest(unittest.TestCase):
    def test_levels_and_no_raw_material(self):
        sources=registry()
        self.assertEqual(len(sources), 113)
        rows=json.loads(OUT.read_text())['lessons']
        self.assertEqual(len(rows),len({r['id'] for r in rows}))
        for row in rows:
            c=row['content']
            self.assertEqual(c['level']=='BEPC',row['series']==[])
            self.assertEqual([b['type'] for b in c['blocks']],['text','card','choice','gap','summary'])
            self.assertNotRegex(json.dumps(c),r'https?://|@|[.]pdf|[.]docx')
            choices=c['blocks'][2]['data']
            self.assertIn(choices['answer'],range(3))
            self.assertEqual(len(set(choices['options'])),3)

    def test_calculate_from_changed_text_and_isolate_series(self):
        item=dict(id='1',level='BEPC',series=[],subject='Physique-Chimie',
                  text='masse m = 2 kg tombe à 4 m du sol à la vitesse v = 6 m/s. g = 10 N/kg')
        def answer():
            rows=compile_rows([item])[0]['lessons']
            case=next(r for r in rows if r['content']['title']=='Énergie d’un objet en chute')
            return case['content']['blocks'][3]['data']['answer']
        self.assertEqual(answer(),'116')
        item['text']=item['text'].replace('2 kg','3 kg')
        self.assertEqual(answer(),'174')
        item['series']=['A']
        with self.assertRaises(ValueError):
            compile_rows([item])

    def test_same_problem_in_two_series(self):
        item=dict(level='BAC',subject='Mathématiques',
                  text='4 boules noires, 3 boules blanches et 5 boules rouges')
        rows=compile_rows([dict(item,id=s,series=[s]) for s in ['A1','D']])[0]['lessons']
        urn=[r for r in rows if r['content']['title'].startswith('Trois boules')]
        self.assertEqual(len(urn),1)
        self.assertEqual(urn[0]['series'],['A1','D'])
        self.assertEqual(urn[0]['content']['blocks'][3]['data']['answer'],'220')
