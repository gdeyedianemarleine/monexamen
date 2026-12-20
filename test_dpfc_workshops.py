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
        self.assertTrue(ref["urls"][0].endswith("#page=8"))
        ref = self.ref("Limite", "BAC", "Mathématiques", ["A", "A1", "A2", "C", "D", "E"])
        self.assertEqual(ref["tracks"], ["A1", "A2", "C", "D"])
        self.assertEqual(ref["status"], "partiel")

    def test_support_pages(self):
        for title, pages in {
            "Vitesse": [7, 7], "Circuit": [17, 15], "Pesanteur": [9, 8],
            "Volume": [27, 24], "Conversions de kg en g": [27, 24],
            "Lumière": [22, 19], "Énergie électrique": [19, 17],
            "Mesurer une période": [16, 14],
        }.items():
            with self.subTest(title=title):
                ref = self.ref(title, "BAC", series=["C", "D"])
                self.assertEqual(ref["status"], "partiel")
                self.assertEqual(ref["tracks"], ["C", "D"])
                for s, url, page in zip(ref["tracks"], ref["urls"], pages):
                    self.assertTrue(url.endswith(f"Terminale%20{s}.pdf#page={page}"))
        ref = self.ref("Distributivité", "BAC", "Mathématiques", ["A1", "A2", "C", "D", "E"])
        self.assertEqual(ref["status"], "partiel")
        self.assertEqual(ref["tracks"], ["A1", "A2", "C", "D"])
        self.assertEqual([int(url.split("#page=")[1]) for url in ref["urls"]], [9, 9, 13, 14])

    def test_technical_evidence(self):
        ref = self.ref("Partager une imprimante sur un réseau local", subject="Informatique")
        self.assertTrue(ref["urls"][0].endswith("/programme-TICE.pdf#page=38"))
        ref = self.ref("Décoder un nombre binaire", subject="Informatique")
        self.assertEqual(ref["status"], "non_repere")
        for track in ("GC2", "G2", "F", "F4", "B"):
            ref = self.ref("Pythagore", "BAC", "Mathématiques", [track])
            self.assertEqual(ref["status"], "non_repere")
            self.assertEqual(ref["tracks"], [])

    def test_duplicates(self):
        with self.assertRaises(ValueError):
            audit(self.rows[:1] * 2)


if __name__ == "__main__":
    unittest.main()
