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
