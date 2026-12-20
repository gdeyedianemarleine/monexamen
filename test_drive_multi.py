import json
import unittest
from hashlib import sha256

from ops.drive_lesson import generate
from ops.drive_multi import generate_many
from ops.drive_sync import validate


class DriveMultiTests(unittest.TestCase):
    def make(self,text,level='BEPC',series=None,subject='Physique-Chimie'):
        args=(text,level,series or [],subject,sha256(text.encode()).hexdigest())
        rows=generate_many(*args)
        self.assertTrue(2<=len(rows)<=5)
        self.assertEqual(rows,generate_many(*args))
        validate({'lessons':rows})
        self.assertEqual(len({r['content']['title'] for r in rows}),len(rows))
        for index in (1,2,3):
            self.assertEqual(len({r['content']['blocks'][index]['data']['text']
                                  for r in rows}),len(rows))
        for row in rows:
            self.assertEqual(row['series'],sorted(series or []))
            self.assertEqual(row['content']['subject'],subject)
            self.assertEqual(row['content']['level'],level)
            data=row['content']['blocks'][2]['data']
            self.assertTrue(0<=data['answer']<3)
        return args,rows

    def test_short_numeric_sources(self):
        for text in ['La masse et le poids sont deux grandeurs différentes.',
                     'La loupe et les lunettes sont constituées de lentilles.',
                     'Une bobine d’inductance L=100mH est parcourue par un courant.']:
            with self.subTest(text):
                args,rows=self.make(text)
                self.assertEqual(rows[0],generate(*args))

    def test_profile_specific_and_stable(self):
        text='Un conducteur ohmique de résistance 15 Ω est traversé par un courant électrique.'
        args,rows=self.make(text,'BAC',['F2','F1'],'Électronique')
        self.assertEqual(rows[0],generate(*args))
        self.assertEqual(rows,generate_many(text,'BAC',['F1','F2'],'Électronique',args[-1]))
        self.assertEqual(len(rows),3)
        quiz=rows[0]['content']['blocks'][2]['data']
        self.assertEqual(quiz['options'][quiz['answer']],'45 V')
        self.assertNotIn(text,json.dumps(rows,ensure_ascii=False))

    def test_multiple_subjects(self):
        self.make('Dans un triangle rectangle, le côté opposé à l’angle droit est l’hypoténuse.',
                  subject='Mathématiques')
        self.make('La photosynthèse permet aux plantes de produire leur matière organique.',
                  subject='Sciences de la Vie et de la Terre')
        self.make('Une urne contient six boules, on effectue un tirage sans remise.',
                  'BAC',['A1'],'Mathématiques')

    def test_reorder_unrecognised_subjects(self):
        for subject,text in [
            ('Anglais','The students explain how sunlight affects the growth of flowers.'),
            ('Espagnol','La población de la ciudad aumenta porque llegan nuevos habitantes.'),
            ('Allemand','Die Pflanze braucht für das Wachstum ausreichend Wasser und Licht.'),
            ('Histoire-Géographie','Le port relie les producteurs aux marchés étrangers.'),
            ('Gestion administrative','Un agenda permet de planifier les rendez-vous et de limiter les oublis.'),
        ]:
            with self.subTest(subject):
                args,rows=self.make(text,'BAC',['G1'],subject)
                if subject != 'Allemand':
                    self.assertEqual(rows[0],generate(*args))
                exercise=rows[-1]['content']['blocks']
                self.assertTrue(rows[-1]['content']['title'].startswith('Remettre en ordre'))
                choice=exercise[2]['data']
                self.assertIn(choice['options'][choice['answer']],text)
                gap=exercise[3]['data']
                self.assertEqual(gap['text'].splitlines()[-1].replace('____',gap['answer']),text)

    def test_quarantine(self):
        text='Un conducteur ohmique de résistance 15 Ω est traversé par un courant électrique.'
        for sample in ['', 'illisible' * 80, text+' Matricule 321XYZ', text+'\nContact : 01 23 45 67 89',
                       text+' test@example.org']:
            with self.subTest(sample), self.assertRaises(ValueError):
                generate_many(sample,'BEPC',[],'Physique-Chimie','b'*64)
        with self.assertRaises(ValueError):
            generate_many(text,'BEPC',['D'],'Physique-Chimie','b'*64)
