import json
import tempfile
import unittest
from pathlib import Path
from server import CAT, WEB, Problem, validate, change, catalog, connect
import server


class Engine(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.addCleanup(setattr, server, "DB", server.DB)
        server.DB = str(Path(tmp.name) / "test.sqlite")
        self.db = connect()
        self.addCleanup(self.db.close)
        self.doc = json.loads((WEB / "example.json").read_text())
        self.req = dict(id="", revision=0, note="", content=self.doc)

    def run_action(self, action, role="author"):
        with self.db:
            row = change(self.db, role, dict(self.req, action=action))
        self.req.update(id=row["id"], revision=row["revision"])
        return row

    def test_publishing(self):
        self.run_action("save")
        self.run_action("submit")
        self.assertRaises(Problem, self.run_action, "publish")
        self.assertRaises(Problem, self.run_action, "save")
        self.assertFalse(catalog(self.db, None))
        self.req["note"] = "Préciser la source"
        self.run_action("return", "reviewer")
        self.doc["source"] = "Source corrigée"
        self.run_action("submit")
        self.doc["title"] = "Nouvelle leçon"
        self.run_action("publish", "reviewer")
        self.run_action("save")
        self.assertNotEqual(
            catalog(self.db, None)[0]["content"]["title"], self.doc["title"]
        )
        self.run_action("submit")
        self.run_action("publish", "reviewer")
        self.assertEqual(
            catalog(self.db, None),
            [dict(id=self.req["id"], version=2, content=self.doc)],
        )
        self.assertEqual(len(catalog(self.db, "author")), 2)

    def test_concurrent(self):
        self.run_action("save")
        self.req["revision"] = 0
        self.assertRaises(Problem, self.run_action, "save")

    def test_subjects(self):
        self.assertEqual(len(set(CAT["subjects"])), 13)
        for name in CAT["subjects"]:
            validate(dict(self.doc, subject=name))

    def test_schema(self):
        for bad in [
            dict(schema=2),
            dict(blocks=[]),
            dict(blocks=self.doc["blocks"] * 2),
            dict(title=""),
        ]:
            self.assertRaises(Problem, validate, {**self.doc, **bad})
        quiz = self.doc["blocks"][11]
        for key, value in [("options", ["a", "a"]), ("answer", True), ("answer", 10)]:
            old = quiz["data"][key]
            quiz["data"][key] = value
            self.assertRaises(Problem, validate, self.doc)
            quiz["data"][key] = old
