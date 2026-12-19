from collections import Counter
import json
import unittest

from prepare import TARGET, MODELS, prepare
from server import CAT, validate, Problem


class Models(unittest.TestCase):
    def test_bundle(self):
        docs = prepare()
        self.assertEqual(json.loads(TARGET.read_text()), docs)
        self.assertEqual(set(CAT["subjects"]), {d["subject"] for d in docs})
        self.assertEqual(len({d["title"] for d in docs}), len(docs))
        labs = Counter(
            b["settings"]["model"]
            for d in docs
            for b in d["blocks"]
            if b["type"] == "lab"
        )
        self.assertEqual(labs, Counter(model for model, _ in MODELS.values()))

    def test_invalid_simulation(self):
        docs = prepare()
        for doc in docs:
            for b in doc["blocks"]:
                if b["type"] == "lab":
                    b["settings"]["model"] = "unknown"
                    with self.assertRaises(Problem):
                        validate(doc)
                    return
        self.fail("Simulation absente")

    def test_revision_links(self):
        refs = json.loads((TARGET.parent / "curriculum.json").read_text())
        docs = {d["title"]: d for d in prepare()}
        groups = refs["progression"]
        self.assertEqual(len(groups), 157)
        self.assertEqual(len({g["revision"] for g in groups}), len(groups))
        for group in groups:
            doc = docs[group["revision"]]
            self.assertEqual(doc["subject"], group["subject"])
            self.assertEqual(doc["level"], group["level"])
            question, = [b["data"] for b in doc["blocks"] if b["type"] == "choice"]
            self.assertEqual(len(set(question["options"])), 3)
            self.assertIn(question["answer"], range(3))
            self.assertTrue(question["feedback"].strip())
