"""Tests reproductibles depuis la racine avec python -m unittest content.test_content."""

import json
import unittest
from collections import Counter
from .build import HERE, SUBJECTS, collect, coverage
from server import validate


class ContentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.docs = json.loads((HERE / "lessons.json").read_text(encoding="utf-8"))

    def test_reproducible_export(self):
        self.assertEqual(self.docs, collect())
        self.assertEqual(
            (HERE / "couverture.csv").read_text(encoding="utf-8-sig"),
            coverage(self.docs),
        )

    def test_coverage(self):
        self.assertEqual(set(SUBJECTS), {d["subject"] for d in self.docs})
        self.assertEqual(len(set(d["title"] for d in self.docs)), len(self.docs))
        for subject in SUBJECTS:
            levels = Counter(d["level"] for d in self.docs if d["subject"] == subject)
            expected = {"EDHC": ["BEPC"], "Philosophie": ["BAC"]}.get(
                subject, ["BEPC", "BAC"]
            )
            self.assertGreaterEqual(sum(levels.values()), 4, subject)
            for level in expected:
                self.assertGreaterEqual(levels[level], 2, (subject, level))

    def test_lessons_and_corrections(self):
        for lesson in self.docs:
            with self.subTest(title=lesson["title"]):
                validate(lesson)
                blocks = {b["type"]: b for b in lesson["blocks"]}
                self.assertTrue(
                    set(
                        "situation objective prior discovery text example card guided practice summary choice gap remedy next".split()
                    )
                    <= blocks.keys()
                )
                self.assertEqual(blocks["objective"]["data"]["text"], lesson["skill"])
                for mode in ("choice", "gap"):
                    self.assertGreater(len(blocks[mode]["data"]["feedback"]), 15)
                self.assertEqual(len(blocks["gap"]["data"]["answer"].split()), 1)
                gap_answer = blocks["gap"]["data"]["answer"]
                self.assertEqual(gap_answer, gap_answer.strip())
                self.assertGreater(len(blocks["card"]["data"]["answer"]), 5)
