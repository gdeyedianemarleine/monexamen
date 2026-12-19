from collections import Counter
import unittest

from ops.audit_catalogue import audit


class CatalogueTest(unittest.TestCase):
    def test_references_and_versions(self):
        rows = list(audit())
        self.assertEqual(len({r[-1] for r in rows}), 599)
        self.assertEqual(Counter(r[5] for r in rows),
                         {'Direct': 383, 'Appui': 56, 'Référentiel à obtenir': 160})
        for row in rows:
            if row[3] == 'GC2':
                self.assertEqual(row[5], 'Référentiel à obtenir')
            if row[5] == 'Direct':
                self.assertTrue(row[6] and row[7])
