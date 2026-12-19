from collections import Counter
from copy import deepcopy
import json
from unittest import TestCase

from content import spec_bati, spec_elec, spec_gestion, spec_sciences, spec_humanites, spec_langues
from ops.special_papers import ASSETS, TRACKS, documents
from server import CAT, validate


class Specialites(TestCase):
    def test_exercises(self):
        technical = spec_bati.collection() + spec_elec.collection() + spec_gestion.collection()
        general = spec_sciences.collection() + spec_humanites.collection() + spec_langues.collection()
        self.assertEqual(Counter(tuple(r['series']) for r in technical), {(t,): 3 for t in TRACKS})
        self.assertEqual({r['content']['subject'] for r in general}, set(CAT['subjects']))
        self.assertEqual(len({r['content']['title'] for r in technical + general}), 40)
        for row in technical + general:
            validate(row['content'], strict=True)
            blocks = {b['type']: b['data'] for b in row['content']['blocks']}
            question = blocks['choice']
            self.assertEqual(question['options'][question['answer']], blocks['card']['answer'])
            self.assertTrue(blocks['gap']['feedback'])
            self.assertTrue(row['ref']['urls'][0].startswith('https://'))

    def test_archive_scope(self):
        index = json.loads((ASSETS / 'documents.json').read_text())
        papers = documents(index)
        self.assertEqual(len({r['id'] for r in papers}), 28)
        shared = [r for r in papers if 'F3' in r['series']]
        self.assertEqual(len(shared), 3)
        for row in shared:
            self.assertEqual(row['series'], ['F1', 'F2', 'F3', 'F4'])
            self.assertEqual(row['subject'], 'Mathématiques')
        altered = deepcopy(index)
        for meta in altered.values():
            if meta['id'] == shared[0]['id']:
                meta['id'] = '0' * 64
        with self.assertRaises(ValueError):
            documents(altered)
