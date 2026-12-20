from copy import deepcopy
import json
from unittest import TestCase

from ops.bank import MARK, metadata
from ops.drive_lesson import generate
from ops.drive_sources import registry
from ops.feed_sources import source


class FeedSources(TestCase):
    def setUp(self):
        self.original = registry()[0]
        self.digest = self.original['sha256']
        self.lessons = [
            generate('La masse et le poids sont des grandeurs différentes.', 'BEPC', [],
                     'Physique-Chimie', self.digest),
            generate('La loupe est une lentille convergente qui grossit les caractères.',
                     'BEPC', [], 'Physique-Chimie', '1' * 64),
        ]

    def test_projection(self):
        private = 'Nom : Albert Exemple /inbox/secret.docx contact@exemple.ci'
        original = dict(self.original, name=private, path=private, text=private)
        for lesson in self.lessons:
            lesson['content']['raw'] = private
        row = source(self.lessons, self.digest, private, original)
        self.assertNotIn('secret', json.dumps(row))
        self.assertNotIn(self.digest, json.dumps(row))
        self.assertEqual((row['title'], row['year'], row['kind']),
                         (original['title'], '2026', 'Devoir'))
        self.assertEqual(row['watermark'], MARK)
        self.assertNotEqual(row['id'], metadata(original)['id'])
        self.assertEqual(row['id'], source(self.lessons[:1], self.digest, '')['id'])
        self.assertEqual(row['related'], [lesson['id'] for lesson in self.lessons])
        self.assertEqual((row['count'], row['questions']), (2, 2))
        for n, lesson in enumerate(self.lessons):
            doc = lesson['content']
            choice = doc['blocks'][2]['data']
            self.assertEqual(row['sections'][n][0], doc['title'])
            self.assertIn(doc['blocks'][1]['data']['answer'], row['sections'][n][1])
            self.assertEqual(row['quiz'][n], [n, choice['text'], choice['options'],
                                              choice['answer'], choice['feedback']])

    def test_title_and_dates(self):
        row = source(self.lessons, self.digest, 'Devoir 2019')
        self.assertEqual(row['title'], self.lessons[0]['content']['title'])
        self.assertEqual(row['year'], '')
        corrected = dict(self.original, kind='Corrigé', title='Guide, édition 2021')
        self.assertEqual(source(self.lessons, self.digest, '', corrected)['year'], '')
        for kind in ['Exercice', 'Cours']:
            course = dict(self.original, kind=kind, title='Les forces')
            sheet = source(self.lessons, self.digest, '', course)
            self.assertEqual((sheet['title'], sheet['kind']), ('Les forces', kind))

    def test_comparison(self):
        data = self.lessons[0]['content']['blocks'][0]['data']
        data['text'] = 'x < 7 et y > 3'
        self.assertIn(data['text'], source(self.lessons, self.digest, '')['sections'][0][1])
        data['text'] = '<script>texte</script>'
        with self.assertRaises(ValueError):
            source(self.lessons, self.digest, '')

    def test_conversion_choices(self):
        lesson = self.lessons[0]
        lesson['content']['title'] = 'Conversions de g en mg'
        choice = lesson['content']['blocks'][2]['data']
        choice.update(options=['200000', '200', '2000000'], answer=0)
        row = source([lesson], self.digest, '')
        self.assertEqual(row['quiz'][0][2], ['200 000', '200', '2 000 000'])
        choice['options'][2] = '1234567'
        with self.assertRaises(ValueError):
            source([lesson], self.digest, '')

    def test_reject_conflicts(self):
        bac = generate('La masse et le poids sont des grandeurs différentes.',
                       'BAC', ['F2'], 'Physique-Chimie', self.digest)
        self.assertEqual(source([bac], self.digest, '')['series'], ['F2'])
        for rows in [[], [bac, *self.lessons], self.lessons * 2]:
            with self.assertRaises(ValueError):
                source(rows, self.digest, '')
        with self.assertRaises(ValueError):
            source(self.lessons, 'f' * 64, '', self.original)
        for field, value in [('answer', 3), ('answer', True), ('feedback', 'prof@exemple.ci')]:
            bad = deepcopy(self.lessons)
            bad[0]['content']['blocks'][2]['data'][field] = value
            with self.assertRaises(ValueError):
                source(bad, self.digest, '')
