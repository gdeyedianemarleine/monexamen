import json
import re
import unittest

from ops.drive_class import _SUBJECTS
from ops.drive_lesson import generate, SUBJECTS


TEXT = ('La photosynthèse permet aux plantes de produire de la matière organique. '
        'Les feuilles captent la lumière grâce à la chlorophylle.')
SHA = 'ab' * 32


class DriveLesson(unittest.TestCase):
    def check_row(self, row):
        self.assertEqual(set(row), {'id', 'version', 'series', 'content'})
        self.assertRegex(row['id'], r'^[0-9a-f]{32}$')
        self.assertIs(type(row['version']), int)
        doc = row['content']
        self.assertEqual(doc['schema'], 1)
        blocks = doc['blocks']
        self.assertEqual([b['type'] for b in blocks], ['text', 'card', 'choice', 'gap', 'summary'])
        for b in blocks:
            self.assertEqual(b['id'], b['type'])
            self.assertEqual(b['alt'], '')
            self.assertEqual(b['schema'], 1)
            self.assertEqual(b['settings'], {'points': 1} if b['type'] in ('choice', 'gap') else {})
            labels = [b['data']['text'], doc['title'], doc['skill']]
            if b['settings']:
                labels.append(b['data']['feedback'])
            if b['type'] in ('card', 'gap'):
                labels.append(b['data']['answer'])
            if b['type'] == 'choice':
                choices = b['data']['options']
                self.assertEqual(len(choices), 3)
                self.assertEqual(len(set(choices)), 3)
                self.assertIn(b['data']['answer'],range(3))
                labels.extend(choices)
            for label in labels:
                self.assertTrue(label.strip())
                self.assertLessEqual(len(label.encode('utf-16-le'))//2, 1600)
                self.assertNotRegex(label, re.compile(r'https?://|www\.|@', re.I))

    def test_reconstruction(self):
        row = generate(TEXT,'BEPC',[],'Sciences de la Vie et de la Terre',SHA)
        self.check_row(row)
        self.assertNotIn(SHA, json.dumps(row))
        self.assertIn('Photosynthèse', row['content']['title'])
        _, _, quiz, gap, _ = [block['data'] for block in row['content']['blocks']]
        self.assertEqual(quiz['options'][quiz['answer']], 'photosynthèse')
        for data, answer in [(quiz,'photosynthèse'),(gap,gap['answer'])]:
            prompt = data['text'].splitlines()[-1]
            self.assertIn(prompt.lower().replace('____',answer), TEXT.lower())

    def test_new_values_and_stable_identity(self):
        def make(r, series):
            return generate(f'Un résistor de résistance R = {r} Ω est traversé par un courant.',
                            'BAC',series,'Électrotechnique',SHA)
        row = make(27,['F1','F2'])
        self.check_row(row)
        self.assertEqual(row,make(27,['F2','F1']))
        self.assertNotEqual(row['id'],make(27,['F2'])['id'])
        self.assertNotEqual(row['version'],make(11,['F2','F1'])['version'])
        quiz, gap = [b['data'] for b in row['content']['blocks'][2:4]]
        self.assertEqual(quiz['options'][quiz['answer']],'81 V')
        self.assertIn('108 V', gap['text'])
        self.assertEqual(gap['answer'],'4')

    def test_geometry(self):
        row = generate('Dans un triangle rectangle, l’hypoténuse est le côté opposé à l’angle droit.',
                       'BEPC',[],'Mathématiques',SHA)
        self.check_row(row)
        self.assertEqual(row['content']['blocks'][3]['data']['answer'],'12')

    def test_all_subjects(self):
        self.assertTrue(set(_SUBJECTS) <= SUBJECTS)
        for subject in SUBJECTS:
            with self.subTest(subject=subject):
                self.check_row(generate(TEXT,'BAC',['GC2'],subject,SHA))

    def test_private_or_unusable(self):
        for unsafe in ['Kouadio Adjoua', 'Nom : Kouadio', 'Prénom : Adjoua', '01 42 34 55 99',
                       'élève@mail.invalid','www.exemple.org', 'https://drive.google.com',
                       'Matricule 2345X', '+225 07 01 02 03 04', 'Tél : 0000', 'Adresse : cité']:
            with self.subTest(unsafe), self.assertRaises(ValueError):
                generate(TEXT+'\n'+unsafe,'BEPC',[],'Français',SHA)
        for bad in ['',None, 'x..:/ ZZZ 1', 'a'*200,'Carte de cours.pdf',
                    '~~%%% $$$$$ CTT TRST NNXZ %% [[[[', 'la la la la la la la la la la la']:
            with self.subTest(bad), self.assertRaises(ValueError):
                generate(bad,'BEPC',[],'Français',SHA)

    def test_bad_metadata(self):
        for lv, series, subject, digest in [('BEPC',['D'],'EPS',SHA), ('BAC',[],'EPS',SHA),
            ('BAC',['F4','F4'],'EPS',SHA),('BAC',['A3'],'EPS',SHA),('BAC',['C'],'autre',SHA),
            ('BAC','GC2','EPS',SHA), ('BEPC',[],'EPS','')]:
            with self.subTest(level=lv,series=series), self.assertRaises(ValueError):
                generate(TEXT,lv,series,subject,digest)

    def test_physics_applications(self):
        for text,answer in [
            ('La masse et le poids sont deux grandeurs différentes.', '3'),
            ('La loupe et les lunettes sont constituées de lentilles.', 'convergente'),
            ('Une bobine d’inductance L=100mH est parcourue par un courant.', '800')
        ]:
            row=generate(text,'BEPC',[],'Physique-Chimie',SHA)
            self.check_row(row)
            self.assertEqual(row['content']['blocks'][3]['data']['answer'],answer)
