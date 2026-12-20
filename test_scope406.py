import copy
import unittest
from ops import dpfc_base, dpfc_workshops
from ops.national_review import load_bank
from ops.scope406 import enrich
from ops.reinforcement import original


class ScopeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        _, pack = load_bank()
        cls.rows = {row["order"]: original(row) for row in pack["lessons"]}
        cls.refs = dpfc_base.audit(cls.rows.values())
        cls.workshops = pack["workshops"]["lessons"]

    def test_heading_and_subject_pages(self):
        for number, page in ((65, 7), (78, 24), (23, 6), (24, 6), (99, 6), (252, 6)):
            with self.subTest(number=number):
                row = self.rows[number]
                source = self.refs[row["id"]]
                before = copy.deepcopy(source)
                ref = enrich(row, source)
                self.assertEqual(source, before)
                self.assertEqual(ref["status"], source["status"])
                self.assertEqual(ref["tracks"], ["A", "C", "D"])
                self.assertTrue(ref["urls"][-1].endswith(f"#page={page}"))
                self.assertEqual(ref["urls"][:-1], source["urls"])
                self.assertEqual(enrich(row, ref), ref)

    def test_no_series_inference_or_change_to_content(self):
        changed = set()
        for number, row in self.rows.items():
            ref = self.refs[row["id"]]
            result = enrich(row, ref)
            if result != ref:
                self.assertEqual(result["tracks"], ["A", "C", "D"])
                changed.add(number)
        self.assertEqual(changed, {23, 24, 31, 32, *range(65, 81), 99, 100, 252, 253,
                                   263, 264, 265, 266, 401, 402, 409, 410})
        refs = dpfc_workshops.audit(self.workshops)
        additions = []
        for row in self.workshops:
            ref = refs[row["id"]]
            result = enrich(row, ref)
            self.assertEqual(result["status"], ref["status"])
            self.assertEqual(result["tracks"], ref["tracks"])
            if ref == result:
                continue
            additions.append(row["id"])
            self.assertEqual(ref["status"], "partiel")
            self.assertNotIn("E", result["tracks"])
            self.assertTrue(any(url.endswith("#page=105") for url in result["urls"]))
            self.assertEqual(enrich(row, result), result)
            changed = dict(row, content=dict(row["content"], title="Circuit"))
            self.assertEqual(enrich(changed, ref), ref)
        self.assertEqual(len(additions), 41)

    def test_reject_wrong_version_scope_or_reference(self):
        row = self.rows[65]
        ref = self.refs[row["id"]]
        for other in (dict(row, series=["E"]), dict(row, order=66), dict(row, id="bad"),
                      dict(row, content=dict(row["content"], title="Titre modifié"))):
            self.assertIs(enrich(other, ref), ref)
        for other in (dict(ref, urls=ref["urls"][:1]), dict(ref, status="non_repere")):
            self.assertIs(enrich(row, other), other)


if __name__ == "__main__":
    unittest.main()
