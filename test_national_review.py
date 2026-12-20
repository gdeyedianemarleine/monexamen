import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from ops import national_review as review


class NationalReviewTest(unittest.TestCase):
    def test_public_bank(self):
        key, pack = review.load_bank()
        self.assertEqual(len(key), 64)
        rows = pack['lessons'] + pack['workshops']['lessons']
        profiles = {r['id']: ['3e'] if r['content']['level'] == 'BEPC'
                    else (r.get('series') or ['A', 'B']) for r in rows}
        records = review.audit_bank(pack, profiles)
        self.assertEqual(len(records), len(rows))
        self.assertTrue(all(r['choice'] for r in records))
        self.assertTrue(all(r['urls'] and not r['missing'] for r in records if r['status'] == 'direct'))
        with self.assertRaisesRegex(ValueError, 'incomplets'):
            review.audit_bank(pack, {})

    def test_stale_payload(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(review, 'ROOT', Path(tmp)):
            folder = Path(tmp) / 'offline'
            folder.mkdir()
            key = 'a' * 64
            (folder / 'bank-feed.json').write_text(json.dumps({'sha256': key, 'size': 2}))
            (folder / (key + '.json')).write_bytes(b'{}')
            with self.assertRaisesRegex(ValueError, 'Lot incohérent'):
                review.load_bank()

    def test_invalid_questions(self):
        data = dict(text='Calcul', options=['Oui', 'Non'], answer=0, feedback='Explication')
        for change in [dict(options=['Oui', ' oui ']), dict(answer=True),
                       dict(answer=2), dict(feedback=' ')]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                review.check_questions(dict(blocks=[dict(type='choice', data={**data, **change})]))
        with self.assertRaisesRegex(ValueError, 'courte'):
            review.check_questions(dict(blocks=[dict(type='gap', data={**data, 'answer':' '})]))
