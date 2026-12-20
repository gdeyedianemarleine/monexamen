import json
from pathlib import Path
from unittest import TestCase

from ops.competences406 import REVIEWS, enrich
from ops.dpfc_base import audit
from ops.reinforcement import original, course


class Competences406Test(TestCase):
    def test_evidence(self):
        data = Path(__file__).parent / 'mobile/assets/offline.json'
        rows = [original(r) for r in json.loads(data.read_bytes())['lessons']
                if r['order'] in REVIEWS]
        self.assertEqual(len(rows), 29)
        refs = audit(rows)
        direct = set()
        for row in rows:
            ref = refs[row['id']]
            self.assertIs(enrich(row, ref), ref)
            updated = course(row)
            result = enrich(updated, ref)
            self.assertIsNot(result, ref, row['order'])
            self.assertEqual(result['tracks'], ref['tracks'])
            self.assertTrue(set(ref['urls']) <= set(result['urls']))
            if result['status'] == 'direct':
                direct.add(row['order'])
            for change in (dict(id='other'), dict(version=3), dict(series=['F1']),
                           dict(content=dict(updated['content'], title='Modifié'))):
                self.assertIs(enrich(dict(updated, **change), ref), ref)
            for change in (dict(urls=[]), dict(tracks=['F1']), dict(status='revision')):
                altered = dict(ref, **change)
                self.assertIs(enrich(updated, altered), altered)
        self.assertEqual(direct, {14, 25, 29, 34, 42, 161, 423, 484, 571})
