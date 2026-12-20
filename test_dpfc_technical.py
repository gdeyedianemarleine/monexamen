import csv
from collections import Counter
from copy import deepcopy
import json
from pathlib import Path
from unittest import TestCase

from ops.dpfc_technical import lookup, verify_pdf, URL, PAGES

ROOT = Path(__file__).resolve().parent


class TechnicalTest(TestCase):
    @classmethod
    def setUpClass(cls):
        manifest = json.loads((ROOT / 'offline/bank-feed.json').read_bytes())
        pack = json.loads((ROOT / 'offline' / (manifest['sha256'] + '.json')).read_bytes())
        cls.rows = {r['order']: r for r in pack['lessons'] if r['ref']['status'] == 'revision'}

    def test_scope(self):
        self.assertEqual(len(self.rows), 160)
        results = {k: lookup(r) for k, r in self.rows.items() if lookup(r)}
        self.assertEqual(set(results), {532, 533, 534, 535})
        self.assertEqual(Counter(r['status'] for r in results.values()), {'direct': 2, 'partiel': 2})
        self.assertIn('6e', results[534]['topic'])
        self.assertEqual(results[534]['status'], 'partiel')
        for result in results.values():
            self.assertEqual(result['tracks'], [])
            for url in result['urls']:
                path, page = url.split('#page=')
                self.assertEqual(path, URL)
                self.assertTrue(1 <= int(page) <= PAGES)

    def test_no_reuse(self):
        original = self.rows[533]
        row = deepcopy(original)
        row['content']['skill'] += ' modifié'
        self.assertIsNone(lookup(row))
        for key, value in [('series', ['G1']), ('order', 535), ('id', 'X')]:
            self.assertIsNone(lookup({**original, key: value}))
        with self.assertRaises(ValueError):
            verify_pdf(__file__)

    def test_diagnostics_cover_all_unmatched(self):
        with (ROOT / 'content/dpfc/technical_review.csv').open(encoding='utf-8') as f:
            notes = list(csv.DictReader(f, delimiter=';'))
        remaining = {n for n, row in self.rows.items() if lookup(row) is None}
        self.assertEqual(len(notes), len(remaining))
        self.assertEqual({int(r['N°']) for r in notes}, remaining)
        self.assertEqual(len({r['Vérification pédagogique proposée'] for r in notes}), len(notes))
        for note in notes:
            row = self.rows[int(note['N°'])]
            self.assertEqual(note['Identifiant'], row['id'])
            self.assertEqual(note['Compétence visée'], row['content']['skill'])
            self.assertEqual(note['Filtre'], ''.join(row.get('series', [])))
            self.assertTrue(note['Preuve à rechercher'])
