from collections import Counter
from copy import deepcopy
import json
from pathlib import Path
from unittest import TestCase

from ops.dpfc_base import audit


class BaseAudit(TestCase):
    @classmethod
    def setUpClass(cls):
        root = Path(__file__).resolve().parent / 'offline'
        key = json.loads((root / 'bank-feed.json').read_bytes())['sha256']
        cls.rows = json.loads((root / (key + '.json')).read_bytes())['lessons']
        cls.results = audit(cls.rows)

    def result(self, number):
        return self.results[self.rows[number - 1]['id']]

    def test_catalogue(self):
        self.assertEqual(len(self.results), 599)
        self.assertEqual(Counter(r['status'] for r in self.results.values()),
                         {'direct': 393, 'partiel': 50, 'non_repere': 156})
        for record in self.results.values():
            self.assertTrue(record['topic'])
            self.assertEqual(bool(record['urls']), record['status'] != 'non_repere')
            for url in record['urls']:
                self.assertRegex(url, r'^https://dpfc-ci\.net/.+#page=[1-9]\d*$')

    def test_no_extension_to_other_series(self):
        for number in (388, 393, 397, 578):
            record = self.result(number)
            self.assertEqual(record['status'], 'partiel')
            self.assertEqual(record['tracks'], ['A'])
        self.assertEqual(self.result(3)['tracks'], ['C', 'D'])
        for row in self.rows:
            if row.get('series') in (['GC2'], ['F'], ['F2']):
                self.assertEqual(self.results[row['id']]['tracks'], [])
                self.assertEqual(self.results[row['id']]['status'], 'non_repere')

    def test_previous_grades(self):
        for n in (103, 104):
            self.assertEqual(self.result(n)['status'], 'partiel')
        self.assertEqual(self.result(12)['status'], 'direct')
        self.assertEqual([url.split('#')[1] for url in self.result(12)['urls']],
                         ['page=13', 'page=12'])
        self.assertNotIn('photosynthèse', self.result(12)['topic'].lower())

    def test_complementary_guides(self):
        data = json.loads((Path(__file__).parent / 'content/dpfc/base_guides.json').read_bytes())
        docs = {g['id']: g for g in data['guides']}
        self.assertEqual(len(docs), 22)
        self.assertEqual(len(data['matches']), 109)
        for key, match in data['matches'].items():
            number = int(key)
            self.assertEqual(match['id'], self.rows[number - 1]['id'])
            guide = docs[match['guide']]
            self.assertRegex(guide['sha256'], r'^[0-9a-f]{64}$')
            for page in match['pages']:
                self.assertTrue(1 <= page <= guide['pages'])
                self.assertIn(f"{guide['url']}#page={page}", self.result(number)['urls'])
            if match['direct']:
                self.assertTrue(match['note'])
                self.assertEqual(self.result(number)['status'], 'direct')
        self.assertIn('A1', self.result(509)['topic'])
        self.assertEqual(self.result(509)['status'], 'partiel')
        self.assertEqual(self.result(484)['status'], 'partiel')
        self.assertEqual(self.result(488)['status'], 'direct')
        self.assertEqual(self.result(518)['tracks'], ['C'])
        self.assertEqual(self.result(65)['tracks'], [])

    def test_tice(self):
        for n in (533, 535):
            self.assertEqual(self.result(n)['status'], 'direct')
        for n in (532, 534):
            self.assertEqual(self.result(n)['status'], 'partiel')

    def test_mismatched_content_or_references(self):
        changed = deepcopy(self.rows[:3])
        changed[0]['ref']['urls'][0] += '0'
        changed[1]['content']['title'] = 'Titre différent'
        changed[2]['series'] = ['F2']
        self.assertTrue(all(r['status'] == 'non_repere' for r in audit(changed).values()))
        with self.assertRaises(ValueError):
            audit(changed * 2)
