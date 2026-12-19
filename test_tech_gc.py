"""Offline structural and numerical checks for complementary lessons."""

from collections import Counter
from unittest import TestCase
from urllib.parse import urlsplit

from content.tech_gc import lessons
from server import validate


class TechnicalLessonsTest(TestCase):
    def test_scope_and_references(self):
        subjects = {"F2": "Électronique", "F4": "Génie civil", "GC2": "Mathématiques"}
        self.assertEqual(
            Counter(r["series"][0] for r in lessons), {k: 12 for k in subjects}
        )
        self.assertEqual(len({r["content"]["title"] for r in lessons}), 36)
        for row in lessons:
            (track,) = row["series"]
            doc = row["content"]
            validate(doc)
            self.assertEqual(doc["subject"], subjects[track])
            self.assertEqual(doc["level"], "BAC")
            self.assertEqual(row["ref"]["status"], "revision")
            if track == "GC2":
                self.assertIn("Appui transversal", doc["source"])
            (url,) = row["ref"]["urls"]
            self.assertEqual(urlsplit(url).scheme, "https")
            self.assertIn(
                urlsplit(url).hostname,
                {
                    "www.fao.org",
                    "www.allaboutcircuits.com",
                    "opentextbc.ca",
                    "www.itl.nist.gov",
                },
            )

    def test_assessments(self):
        for r in lessons:
            blocks = {b["type"]: b["data"] for b in r["content"]["blocks"]}
            choice = blocks["choice"]
            self.assertEqual(len(set(choice["options"])), 3)
            self.assertEqual(
                choice["options"][choice["answer"]], blocks["card"]["answer"]
            )
            for key in ("choice", "gap"):
                self.assertTrue(blocks[key]["feedback"].strip())
            self.assertRegex(blocks["gap"]["answer"], r"^-?\d+$")

    def test_calculations(self):
        answers = {
            r["content"]["title"]: int(
                next(b for b in r["content"]["blocks"] if b["type"] == "gap")["data"][
                    "answer"
                ]
            )
            for r in lessons
        }
        self.assertEqual(
            answers["Calculer la matière d’une buse creuse"], 500 * 3.14 * 100 / 1000
        )
        self.assertEqual(
            answers["Quantifier la dispersion d’un échantillon"], (3**2 + 3**2) / 2
        )
        self.assertEqual(answers["Choisir la résolution d’un convertisseur"], 2**6 - 1)
