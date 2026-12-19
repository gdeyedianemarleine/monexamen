"""Coverage of original solutions must never imply a ministry endorsement."""
import json
from pathlib import Path
import unittest

import paper_catalog
import source_bank
import activity_generator
import server


class Proposals(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = json.loads(paper_catalog.read())
        cls.sources = list(source_bank.proposals())

    def test_exact_coverage(self):
        gaps = [p for p in self.rows if p["kind"] == "annale"
                and not any(c["kind"] == "corrigé" for c in p.get("corrections", []))]
        self.assertEqual(len(gaps), 57)
        self.assertEqual(sum(not p.get("corrections") for p in gaps), 48)
        self.assertEqual(len(self.sources), len(gaps))
        self.assertEqual(len(set(s["id"] for s in self.sources)), len(gaps))
        self.assertEqual(len(set(p["proposal"]["id"] for p in gaps)), 28)
        for p in gaps:
            self.assertTrue(p["proposal"]["text"].startswith("## "))
            self.assertGreater(len(p["proposal"]["text"]), 1000)
        self.assertEqual({(r["series"],r["year"]) for r in gaps if r["proposal"].get("limit")},
                         {("F2","2016"),("F2","2010")})
        self.assertFalse(any(r["series"]=="GC2" for r in self.sources))

    def test_subject_and_series_must_match(self):
        doc = json.loads((paper_catalog.SOURCE.parent / "propositions.json").read_text())[0]
        doc["papers"][0]["series"] = "GC2"
        self.assertRaises(ValueError, paper_catalog.attach_proposals,
                          json.loads(paper_catalog.SOURCE.read_text()), [doc])

    def test_bank_generates_and_keeps_authorship(self):
        for source in self.sources:
            self.assertIn("non officiel",source["text"])
            self.assertEqual(source["kind"],"Corrigé")
            if source["figure"]:
                path=Path("mobile/assets/figures") / source["figure"]
                self.assertTrue(path.read_bytes().startswith(b"\x89PNG"))
            for mode in ("exercice","devoir","quiz","jeu"):
                lesson=activity_generator.generate([source],mode,3)
                server.validate(lesson)
                self.assertEqual(lesson["blocks"][-1]["type"],"summary")
                self.assertIn("MISSION",lesson["source"])
