"""Exécuter avec python -m unittest ops.test_fix_workshop_content."""
from copy import deepcopy
import json
from pathlib import Path
import unittest

from .dpfc_workshops import _match
from .drive_multi import _application, _row
from .drive_sync import validate
from .fix_workshop_content import fix


def sample(topic, subject, n, level='BAC', series=('E',)):
    fields = next(_application(topic, subject, n))
    title, intro, card, back, quiz, value, unit, reason, gap, answer, why = fields
    options = [f'{x} {unit}'.strip() for x in (value, value + 1, 2 * value + 1)]
    return _row((level, list(series), subject, '2' * 64),
                (title, intro, card, back, quiz, options, reason, gap, str(answer), why, intro))


class WorkshopContent(unittest.TestCase):
    def test_bank(self):
        path = Path(__file__).resolve().parents[1] / 'mobile/assets/workshops.json'
        rows = json.loads(path.read_bytes())['lessons']
        updated = [fix(row) for row in rows]
        validate({'lessons': updated})
        for before, after in zip(rows, updated):
            self.assertIs(fix(after), after)
            self.assertEqual(before['id'], after['id'])
            self.assertEqual(before['series'], after['series'])
            self.assertEqual(after['version'], before['version'] + int(before != after))
            if _match(before)['status'] == 'direct':
                self.assertIs(before, after)
            doc = after['content']
            if doc['title'] == 'Estimer les pertes d’une machine':
                self.assertIn('375 J', doc['blocks'][2]['data']['text'])
                self.assertIn('75 %', doc['blocks'][2]['data']['feedback'])

    def test_models(self):
        for keyword, subject, n, right, value in [
            ('vitesse', 'Physique-Chimie', 23, '23 m/s', '184'),
            ('lumiere', 'Physique-Chimie', 28, '8400 m', '4200'),
            ('poids', 'Physique-Chimie', 61, '610 N', '122'),
            ('masse volumique', 'Physique-Chimie', 70, '4 g/cm³', '560'),
            ('induction', 'Physique-Chimie', 38, '76 mJ', '304'),
            ('nucleaire', 'Physique-Chimie', 78, '156 mg', '78'),
            ('acide', 'Physique-Chimie', 3, '1 unité', '7'),
            ('integrateur', 'Physique-Chimie', 97, '194 V', '3'),
            ('circuit', 'Physique-Chimie', 88, '176 Ω', '264'),
            ('pythagore', 'Mathématiques', 9, '45 cm', '90'),
            ('limite', 'Mathématiques', 6, '7', '6'),
            ('urne', 'Mathématiques', 20, '60', '19'),
            ('distributivite', 'Mathématiques', 20, '60', '5'),
        ]:
            with self.subTest(keyword=keyword):
                original = sample(keyword, subject, n)
                before = deepcopy(original)
                row = fix(original)
                self.assertEqual(original, before)
                self.assertEqual(row['version'], before['version'] + 1)
                self.assertIs(fix(row), row)
                q, g = (b['data'] for b in row['content']['blocks'][2:4])
                self.assertEqual(q['options'][q['answer']], right)
                self.assertEqual(g['answer'], value)
                self.assertEqual(q['text'], row['content']['skill'])
                self.assertEqual(len(set(q['options'])), 3)
                validate({'lessons': [row]})

    def test_exclusions(self):
        for topic, subject, n in [('induction', 'Physique-Chimie', 5),
                                  ('induction', 'Physique-Chimie', 88),
                                  ('limite', 'Mathématiques', 3)]:
            row = sample(topic, subject, n, 'BEPC', ())
            self.assertIs(fix(row), row)
