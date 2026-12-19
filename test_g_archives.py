from collections import Counter
from pathlib import Path
import unittest

from ops.register_g import SOLUTIONS, group, source_rows
from content import g_tertiaire, g_industrie, g_transversal
from server import validate


class Archives(unittest.TestCase):
    def test_series_and_solutions(self):
        rows = source_rows()
        subjects = {group(r) for r in rows if r["kind"] == "Annale"}
        self.assertEqual(len(subjects), 13)
        self.assertEqual(Counter(r["kind"] for r in rows), {"Annale": 13, "Corrigé": 7})
        full = set()
        for row in rows:
            self.assertTrue(set(row["series"]) <= {"G1", "G2"})
            self.assertGreaterEqual(row["first"], 1)
            self.assertGreaterEqual(row["last"], row["first"])
            self.assertIn(group(row), subjects)
            self.assertTrue(row["url"].startswith("https://www.fomesoutra.com/bac/"))
            if row["kind"] == "Corrigé":
                if row["year"] == "2026":
                    self.assertIn("partiel", row["title"])
                else:
                    full.add(group(row))
        missing = {Path(r["file"]).stem for r in rows
                   if r["kind"] == "Annale" and group(r) not in full}
        self.assertEqual(missing, set(SOLUTIONS))
        for suffix in SOLUTIONS.values():
            doc = Path("content", f"corrige_{suffix}.md").read_text()
            self.assertIn("MISSION", doc)
            self.assertGreater(len(doc), 1000)

    def test_new_cases(self):
        rows = g_industrie.collection()+g_tertiaire.collection()+g_transversal.collection()
        self.assertEqual(Counter(r["series"][0] for r in rows),
                         dict(B=1,F=1,F1=1,F2=1,F3=1,F4=1,G1=4,G2=4,GC2=4))
        for row in rows:
            validate(row["content"], strict=True)
            self.assertEqual(row["ref"]["status"], "revision")
