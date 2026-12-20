from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase

from ops import dpfc_base, dpfc_workshops
from ops.national_review import load_bank
from ops.official406 import SOURCES, enrich, verify_pdfs
from ops.reinforcement import original


class Official406(TestCase):
    @classmethod
    def setUpClass(cls):
        _, pack = load_bank()
        cls.courses = {r['order']: original(r) for r in pack['lessons']}
        cls.workshops = pack['workshops']['lessons']
        cls.refs = dict(dpfc_base.audit(cls.courses.values()), **dpfc_workshops.audit(cls.workshops))

    def test_evidence(self):
        counts = Counter()
        for row in [*self.courses.values(), *self.workshops]:
            ref = self.refs[row['id']]
            result = enrich(row, ref)
            if ref == result:
                continue
            self.assertEqual(ref['status'], 'non_repere')
            self.assertEqual(enrich(row, result), result)
            self.assertIn(row['series'], (['B'], ['G1'], ['G2']))
            if result['tracks']:
                self.assertEqual(result['tracks'], row['series'])
            else:
                self.assertEqual(result['status'], 'partiel')
            self.assertTrue(result['urls'])
            for url in result['urls']:
                path, page = url.split('#page=')
                self.assertIn((path, int(page)), {(u, p) for u, total, _ in SOURCES.values()
                                                   for p in range(1, total + 1)})
            counts[('order' in row, result['status'])] += 1
        self.assertEqual(counts, {(True, 'direct'): 14, (True, 'partiel'): 35,
                                  (False, 'direct'): 1, (False, 'partiel'): 3})

    def test_no_cross_grade_or_inferred_tracks(self):
        for number in (304, 315, 441, 448, 583):
            row = self.courses[number]
            result = enrich(row, self.refs[row['id']])
            self.assertEqual(result['tracks'], [])
            self.assertEqual(result['status'], 'partiel')
        for number in (314, 560, 561, 565, 587):
            row = self.courses[number]
            ref = self.refs[row['id']]
            self.assertEqual(enrich(row, ref), ref)
        for number, page in ((311, 21), (433, 25), (447, 31)):
            row = self.courses[number]
            ref = self.refs[row['id']]
            self.assertTrue(enrich(row, ref)['urls'][-1].endswith(f'#page={page}'))
            changed = dict(row, content=dict(row['content'], skill='Nouvelle compétence'))
            self.assertIs(enrich(changed, ref), ref)
            self.assertIs(enrich(dict(row, series=['GC2']), ref), ref)
            existing = dict(ref, status='partiel', urls=['https://dpfc-ci.net/'])
            self.assertIs(enrich(row, existing), existing)

    def test_hash_rejects_unverified_scan(self):
        with TemporaryDirectory() as tmp:
            (Path(tmp) / 'B.pdf').write_bytes(b'changed')
            with self.assertRaises(ValueError):
                verify_pdfs(tmp)
