"""Contrôle de l'extension générale, indépendant des requêtes réseau."""

from collections import Counter
import json
from pathlib import Path
import unittest

from content.extension_dpfc import collection
from server import validate

ROOT = Path(__file__).parent


class ExtensionDPFC(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = collection()
        cls.index = json.loads((ROOT / "dpfc/progression.json").read_text(encoding="utf8"))

    def test_coverage(self):
        pairs = Counter((r["content"]["subject"], r["content"]["level"]) for r in self.rows)
        self.assertEqual(set(pairs), {(g["subject"], g["level"]) for g in self.index})
        self.assertEqual(len(pairs), 24)
        self.assertGreaterEqual(min(pairs.values()), 2)
        scopes = {(r["content"]["subject"], r["ref"]["scope"]) for r in self.rows}
        self.assertEqual(scopes, {(g["subject"], g["scope"]) for g in self.index})
        existing = json.loads((ROOT / "release.json").read_text(encoding="utf8"))
        titles = {r["content"]["title"] for r in self.rows}
        self.assertEqual(len(titles), len(self.rows))
        self.assertTrue(titles.isdisjoint({v["title"] for v in existing.values()}))

    def test_sources(self):
        scopes = {
            "3e": [], "Tle": [], "Tle A": ["A", "A1", "A2"],
            "Tle A1": ["A1"], "Tle A2": ["A2"], "Tle A1-A2": ["A1", "A2"],
            "Tle C": ["C"], "Tle D": ["D"], "Tle C-D": ["C", "D"],
            "Tle C-D-E": ["C", "D", "E"],
        }
        for row in self.rows:
            d, ref = row["content"], row["ref"]
            with self.subTest(title=d["title"]):
                validate(d)
                self.assertEqual(row["series"], scopes[ref["scope"]])
                self.assertEqual(ref["status"], "appui" if d["subject"] == "EPS" else "direct")
                url, = ref["urls"]
                self.assertTrue(url.startswith("https://dpfc-ci.net/"))
                self.assertTrue(url.endswith(f"#page={ref['page']}"))
                self.assertTrue(any(
                    g["url"] == url and g["level"] == d["level"]
                    and g["subject"] == d["subject"] and g["scope"] == ref["scope"]
                    and ref["topic"].split(" · ")[0] in g["topics"] for g in self.index
                ))

    def test_exercises(self):
        keys = (
            "9 4 16 5 120 70 40 divergente 720 18 AB glucose 7 15 75 "
            "car tirées mais anaphore must after to by porque tristes pero practiques "
            "nicht werde man Wer 2002 35 1991 10 25 automédication présupposé équivoque "
            "6 légende ellipse profil 2 3 Schubert 15 4 12 6 appui"
        ).split()
        questions = set()
        for row, expected in zip(self.rows, keys, strict=True):
            with self.subTest(title=row["content"]["title"]):
                blocks = {b["type"]: b["data"] for b in row["content"]["blocks"]}
                q, card = blocks["choice"], blocks["card"]
                self.assertEqual(card["answer"], q["options"][q["answer"]])
                self.assertEqual(card["text"], q["text"])
                self.assertEqual(blocks["gap"]["answer"], expected)
                for item in [q, blocks["gap"]]:
                    self.assertNotIn(item["text"], questions)
                    questions.add(item["text"])
                    self.assertTrue(item["feedback"])
