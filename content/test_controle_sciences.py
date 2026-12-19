"""Vérifications en mémoire du catalogue scientifique et de ses énoncés isolés."""
from collections import Counter
import json
from pathlib import Path
from unittest import TestCase

from content.build import collect
from content import spec_sciences, extension_dpfc
import extension_lessons
import release_lessons
import tech_lessons
from server import validate

ROOT = Path(__file__).parent
SUBJECTS = ("Mathématiques", "Physique-Chimie", "Sciences de la Vie et de la Terre")


class Sciences(TestCase):
    @classmethod
    def setUpClass(cls):
        originals = collect()
        for doc in originals:
            validate(doc)
        current = {d["title"]: d for d in originals}
        published = [doc for doc, _ in release_lessons.collection().values()]
        # Contrôler les sources avant régénération, sans perdre les quiz supplémentaires.
        for doc in published:
            if doc["title"] in current:
                by_id = {b["id"]: b for b in current[doc["title"]]["blocks"]}
                doc["blocks"] = [by_id.get(b["id"], b) for b in doc["blocks"]]
        published.extend(row["content"] for row in
                         tech_lessons.collection() + extension_lessons.collection())
        cls.docs = [d for d in published if d["subject"] in SUBJECTS]

    def test_inventory(self):
        self.assertEqual(Counter(d["subject"] for d in self.docs),
                         dict(zip(SUBJECTS, (122, 72, 39))))
        questions = Counter()
        for doc in self.docs:
            validate(doc)
            for b in doc["blocks"]:
                if b["type"] in ("choice", "gap"):
                    questions[b["type"]] += 1
                    self.assertTrue(b["data"]["feedback"].strip())
        self.assertEqual(questions, {"choice": 288, "gap": 148})

    def test_scope(self):
        index = json.loads((ROOT / "dpfc/progression.json").read_text())
        groups = [g for g in index if g["subject"] in SUBJECTS]
        self.assertEqual(Counter(g["source"] for g in groups),
                         {"D16": 47, "D18": 18, "D19": 19})
        for row in extension_dpfc.collection() + spec_sciences.collection():
            doc, ref = row["content"], row["ref"]
            if doc["subject"] in SUBJECTS:
                self.assertTrue(any(
                    g["subject"] == doc["subject"] and g["level"] == doc["level"]
                    and g["scope"] == ref["scope"] and g["page"] == ref["page"]
                    and g["url"] in ref["urls"]
                    and ref["topic"].split(" · ")[0] in g["topics"]
                    for g in groups), doc["title"])

    def test_isolated_items(self):
        checks = [
            ("au sommet ?", ("6 m/s", "sans frottement"), "6 m/s"),
            ("pour 200 mL de sang", ("100 ml", "15", "20"), str((20-15)*2)),
            ("reste stable. Quelle est la consommation", ("18", "12", "3 minutes"), "2 unités"),
            ("combien de degrés mesure l’angle en A", ("rectangle en b", "38°"), str(90-38)),
            ("6 unités de CuO", ("2 cuo", "co₂"), str(6//2)),
            ("valeur de x pour y = 12", ("y² = 8x",), str(12**2//8)),
            ("de plus B retient-il", ("78 ml", "54 ml"), str(78-54)),
            ("strictement plus de 6 ventes", ("(20, 7)", "(40, 11)"), "2"),
            ("parmi celles de l’après-midi", ("30", "50", "18", "12"), "24 %"),
        ]
        data = [b["data"] for doc in self.docs for b in doc["blocks"]
                if b["type"] in ("choice", "gap")]
        for fragment, given, answer in checks:
            with self.subTest(fragment=fragment):
                items = [item for item in data if fragment.lower() in item["text"].lower()]
                self.assertEqual(len(items), 1)
                item = items[0]
                for value in given:
                    self.assertIn(value, item["text"].lower())
                result = item["answer"]
                if "options" in item:
                    result = item["options"][result]
                self.assertEqual(result, answer)
