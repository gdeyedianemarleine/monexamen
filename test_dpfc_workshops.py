import copy
import json
from pathlib import Path
import unittest

from ops.dpfc_workshops import audit


class WorkshopMappingTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        path = Path(__file__).resolve().parent / "mobile/assets/workshops.json"
        cls.rows = json.loads(path.read_text("utf-8"))["lessons"]

    def test_catalogue(self):
        original = copy.deepcopy(self.rows)
        refs = audit(self.rows)
        self.assertEqual(original, self.rows)
        self.assertEqual(len(refs), len(self.rows))
        self.assertEqual(refs, audit({"lessons": list(reversed(self.rows))}))
        for row in self.rows:
            ref = refs[row["id"]]
            self.assertEqual(set(ref), {"status", "topic", "urls", "tracks"})
            self.assertIn(ref["status"], {"direct", "partiel", "non_repere"})
            self.assertTrue(ref["topic"])
            self.assertEqual(bool(ref["urls"]), ref["status"] != "non_repere")
            for url in ref["urls"]:
                self.assertRegex(url, r"^https://dpfc-ci\.net/[^# ]+\.pdf#page=[1-9]\d*$")
            self.assertTrue(set(ref["tracks"]) <= set(row["series"]))
            if ref["status"] == "direct":
                self.assertCountEqual(ref["tracks"], row["series"])
            if row["content"]["level"] == "BAC":
                self.assertEqual(len(ref["urls"]), len(ref["tracks"]))

    def ref(self, title, level="BEPC", subject="Physique-Chimie", series=()):
        row = dict(id="test", series=list(series), content=dict(title=title, level=level, subject=subject))
        return audit([row])["test"]

    def test_scope(self):
        self.assertEqual(self.ref("Bobine · inductance de 5 mH")["status"], "non_repere")
        self.assertEqual(self.ref("Limite", subject="Mathématiques")["status"], "non_repere")
        self.assertEqual(self.ref("Bobine", "BAC", series=["C", "D"])["status"], "direct")
        self.assertEqual(self.ref("Bobine", "BAC", series=["F2"])["tracks"], [])
        self.assertEqual(self.ref("Bobine", "BAC", "Électronique", ["C"])["urls"], [])
        self.assertEqual(self.ref("Masse et poids", "BAC")["status"], "non_repere")
        self.assertEqual(self.ref("Autre titre")["status"], "non_repere")

    def test_guide_and_progression(self):
        ref = self.ref("Circuit · deux résistances de 12 Ω")
        self.assertTrue(ref["urls"][0].endswith("#page=28"))
        ref = self.ref("Prédire l’attraction gravitationnelle", "BAC", series=["C", "D", "E"])
        self.assertEqual(ref["status"], "partiel")
        self.assertEqual(ref["tracks"], ["C"])
        self.assertTrue(ref["urls"][0].endswith("#page=10"))
        ref = self.ref("Limite", "BAC", "Mathématiques", ["A", "A1", "A2", "C", "D", "E"])
        self.assertEqual(ref["tracks"], ["A1", "A2", "C", "D"])
        self.assertEqual(ref["status"], "partiel")

    def test_duplicates(self):
        with self.assertRaises(ValueError):
            audit(self.rows[:1] * 2)


if __name__ == "__main__":
    unittest.main()
