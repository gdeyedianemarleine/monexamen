"""Contrôles du lot éditorial B, F, F1 sans dépendance au réseau."""

from collections import Counter
import unittest
from urllib.parse import urlsplit

from content.tech_b import lessons
from server import validate


class TechnicalBooks(unittest.TestCase):
    def test_structure_and_references(self):
        self.assertEqual(Counter(tuple(r["series"]) for r in lessons),
                         {("B",): 12, ("F",): 12, ("F1",): 12})
        self.assertEqual(len({r["content"]["title"] for r in lessons}), 36)
        for row in lessons:
            doc = row["content"]
            with self.subTest(title=doc["title"]):
                validate(doc)
                self.assertEqual(doc["level"], "BAC")
                url, = row["ref"]["urls"]
                ref = urlsplit(url)
                self.assertEqual(ref.scheme, "https")
                self.assertIn(ref.netloc, {"openstax.org", "engineeringstatics.org"})
                self.assertTrue("/pages/" in ref.path or ref.path.endswith(".html"))
                for block in doc["blocks"]:
                    if block["type"] in {"choice", "gap"}:
                        self.assertTrue(block["data"]["feedback"].strip())

    def test_numeric_results_and_card_after_shuffle(self):
        expected = [
            (6000 - 7 * 500) // 250, (70 - 10) // 6, 175 - 140, 30 // 10,
            360 // 8, (25000 + 299) // 300, 320 + 25 - 5, 18 * 100 // 300,
            900 * 100 // 1200, 9200 * 100 // 8000, 200 * 85 // 100, 95 - 15,
            5 * 3 * 2, 122 - 118, 5400 // 27, 6 * 120 // 10, 40 * 7, 250 * 12,
            900 // 30, 450 // 15, 5000 * 10 * 40 // 1000000, 84000 // 8400,
            180 // 60, 2 * 4 * 75,
            600 - 180, 100, 3600 // 45, 120 * 150 // 1000, 900 * 4 // 10,
            450 * 12 // 10, 800 // 4, 80 // 4, 7200 // 120, 600 * 120 // 180,
            75 * 36 // 4, 500 * 7 // 10,
        ]
        for row, value in zip(lessons, expected, strict=True):
            blocks = {b["type"]: b["data"] for b in row["content"]["blocks"]}
            with self.subTest(title=row["content"]["title"]):
                self.assertEqual(blocks["gap"]["answer"], str(value))
                q = blocks["choice"]
                self.assertEqual(q["options"][q["answer"]], blocks["card"]["answer"])
                self.assertEqual(q["text"], blocks["card"]["text"])
