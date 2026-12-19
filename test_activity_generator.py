import json
import unittest
from copy import deepcopy
from pathlib import Path

from activity_generator import generate
from server import validate


def sample(**values):
    source = dict(
        title="Le courant",
        level="BAC",
        subject="Physique-Chimie",
        series="C",
        reference="Manuel p. 34",
        id="doc:123",
        text="La résistance se mesure en ohms. La tension se mesure en volts.",
    )
    return {**source, **values}


def questions(doc):
    return [b for b in doc["blocks"] if b["type"] in ("choice", "boolean", "gap")]


class Activities(unittest.TestCase):
    def test_document_and_final_recap(self):
        for mode in ("quiz", "jeu", "exercice", "devoir"):
            with self.subTest(mode=mode):
                original = sample()
                doc = generate([original], mode, 2)
                validate(doc, strict=True)
                self.assertEqual(len(questions(doc)), 2)
                last = doc["blocks"][-1]
                self.assertEqual(last["type"], "summary")
                self.assertIn("À retenir", last["data"]["text"])
                for q in questions(doc):
                    d = q["data"]
                    self.assertIn(original["reference"], d["feedback"])
                    word = d["options"][d["answer"]] if "options" in d else d["answer"]
                    line = d["text"].splitlines()[-1].replace("____", word)
                    self.assertIn(line, original["text"])
                    self.assertIn(line, last["data"]["text"])
                    if mode == "quiz":
                        self.assertEqual(q["type"], "choice")

    def test_game_has_optional_hint_and_ascending_score(self):
        doc = generate([sample()], "jeu", 2)
        cards = [b["data"] for b in doc["blocks"] if b["type"] == "card"]
        self.assertEqual(len(cards), 2)
        for n, (card, q) in enumerate(zip(cards, questions(doc)), 1):
            word = q["data"]["answer"]
            scrambled = card["text"].splitlines()[1].replace(" · ", "")
            self.assertCountEqual(scrambled, word.lower())
            self.assertNotEqual(scrambled, word.lower())
            self.assertNotIn(word, card["answer"])
            self.assertEqual(q["settings"]["points"], n)

    def test_sources_alternate_with_reference(self):
        s = sample(
            title="Lumière",
            reference="Manuel p. 82",
            text="La lumière se propage en ligne droite dans le vide.",
        )
        doc = generate([sample(), s], "devoir", 3)
        validate(doc)
        for question, page in zip(questions(doc), ["34", "82", "34"]):
            self.assertIn("Manuel p. " + page, question["data"]["feedback"])

    def test_lessons_keep_authored_questions_and_examples(self):
        lesson = json.loads(
            (Path(__file__).parent / "mobile/assets/lessons.json").read_text()
        )[0]
        src = sample(
            title=lesson["title"],
            subject=lesson["subject"],
            level=lesson["level"],
            text="",
            lesson=lesson,
        )
        before = deepcopy(src)
        doc = generate([src], "exercice", 2)
        validate(doc)
        self.assertEqual(src, before)
        self.assertIn("example", [b["type"] for b in doc["blocks"]])
        for old, new in zip(questions(lesson), questions(doc)):
            self.assertEqual(new["type"], old["type"])
            self.assertEqual(new["data"]["answer"], old["data"]["answer"])
            for key in ("text", "feedback"):
                self.assertIn(old["data"][key], new["data"][key])

    def test_ten_long_sources(self):
        items = [
            sample(
                title="A" * 150,
                reference="x" * 500,
                text=f"La tension du générateur numéro {i} vaut {i} volts.",
            )
            for i in range(10)
        ]
        doc = generate(items, "quiz", 10)
        validate(doc)
        self.assertEqual(len(questions(doc)), 10)

    def test_insufficient_or_incompatible_sources(self):
        for args in [
            ([], "jeu", 1),
            ([sample()], "devoir", True),
            ([sample()], "quiz", 11),
            ([sample()], "quiz", 0),
            ([sample()], "autre", 1),
            ([sample(), sample()], "jeu", 3),
            ([sample(text="Trop court.")], "quiz", 1),
            ([sample(text="vide " * 45000)], "quiz", 1),
            ([sample(), sample(level="BEPC")], "devoir", 2),
            ([sample(), sample(subject="Anglais")], "devoir", 2),
        ]:
            with self.assertRaises(ValueError):
                generate(*args)

    def test_every_source_must_contribute(self):
        with self.assertRaises(ValueError):
            generate([sample(), sample(text="Cours sans contenu.")], "devoir", 1)
        with self.assertRaises(ValueError):
            generate([sample(), sample(text="Trop bref.")], "quiz", 2)
        doc = generate([sample(subject="Électrotechnique")], "exercice", 1)
        validate(doc)

    def test_exercise_offers_help_but_assignment_does_not(self):
        for mode, expected in (("exercice", 2), ("devoir", 0)):
            doc = generate([sample()], mode, 2)
            self.assertEqual(sum(b["type"] == "card" for b in doc["blocks"]), expected)

    def test_explicit_math_prioritized_and_explained(self):
        src = sample(
            text="Une phrase ordinaire précède le devoir.\n"
            "Quelle est la valeur de x si 3x = 15 ? | 5 | On divise par trois. Le résultat est cinq.\n"
            "Combien vaut 4 × 3 ? | 12 | Douze est le triple de quatre."
        )
        for mode in ("devoir", "exercice", "quiz"):
            doc = generate([src], mode, 2)
            validate(doc)
            q, r = questions(doc)
            d = q["data"]
            self.assertIn("3x = 15 ?", d["text"])
            self.assertIn("Le résultat est cinq.", d["feedback"])
            self.assertIn("On divise par trois.", doc["blocks"][-1]["data"]["text"])
            if mode == "quiz":
                self.assertEqual(q["type"], "choice")
                self.assertCountEqual(d["options"], ["5", "12"])
                self.assertEqual(d["options"][d["answer"]], "5")
            else:
                self.assertEqual(q["type"], "gap")
                self.assertEqual(d["answer"], "5")
                self.assertEqual(r["data"]["answer"], "12")

    def test_explicit_game_and_single_answer_quiz(self):
        src = sample(
            text="Question | Réponse | Explication\n"
            "Quelle grandeur se mesure en volts ? | tension | Le voltmètre mesure la tension."
        )
        for mode in ("jeu", "quiz"):
            doc = generate([src], mode, 1)
            validate(doc)
            q = questions(doc)[0]
            self.assertEqual(q["type"], "gap")
            self.assertEqual(q["data"]["answer"], "tension")
            if mode == "jeu":
                card = next(b for b in doc["blocks"] if b["type"] == "card")
                self.assertIn("Quelle grandeur", card["data"]["text"])
                self.assertCountEqual(
                    card["data"]["text"].splitlines()[1].replace(" · ", ""), "tension"
                )
            with self.assertRaises(ValueError):
                generate([src], mode, 2)

    def test_excluded_triples_never_become_free_text(self):
        src = sample(
            text="La question commence ici. Combien font cinq plus cinq ? | 10 | Le résultat est un nombre pair.\n"
            "Autre question longue | | Une explication sans réponse."
        )
        with self.assertRaises(ValueError):
            generate([src], "jeu", 1)
        with self.assertRaises(ValueError):
            generate([src], "devoir", 2)
