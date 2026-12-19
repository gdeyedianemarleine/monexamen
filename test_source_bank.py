import base64
from contextlib import closing
from http.client import HTTPConnection
import json
import os
import secrets
import tempfile
import threading
import unittest
from unittest.mock import patch

import server
from test_document_extract import docx


class SourceBankTests(unittest.TestCase):
    def setUp(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(server, "DB", folder + "/bank.sqlite"))
        self.enterContext(patch.object(server, "budget", server.RequestBudget()))
        self.keys = {r: secrets.token_hex(24) for r in ("author", "reviewer", "superadmin")}
        self.enterContext(patch.dict(os.environ, MISSION_MODE="local", **{
            "MISSION_" + r.upper(): k for r, k in self.keys.items()
        }))
        http = server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)
        threading.Thread(target=http.serve_forever, args=(0.03,), daemon=True).start()
        self.addCleanup(http.server_close)
        self.addCleanup(http.shutdown)
        self.port = http.server_port
        self.data = dict(action="save", title="Le courant", level="BAC", subject="Physique-Chimie",
                         series="GC2", kind="Cours", rights=True, reference="Livre page 2",
                         text="La résistance se mesure en ohms. La tension se mesure en volts.")

    def call(self, payload, expected=200, role="superadmin", path="/api/sources"):
        headers = {"Content-Type": "application/json"}
        if role:
            headers["Authorization"] = "Bearer " + self.keys[role]
        with closing(HTTPConnection("127.0.0.1", self.port, timeout=8)) as client:
            client.request("POST" if payload else "GET", path,
                           json.dumps(payload) if payload else None, headers)
            response = client.getresponse()
            data = json.load(response)
            self.assertEqual(response.status, expected, str(data)[:120])
            return data

    def test_private_sources_and_roles(self):
        for role in ("author", "reviewer", None):
            self.call(self.data, 403, role)
        with patch.dict(os.environ, MISSION_SUPERADMIN=self.keys["reviewer"]):
            self.assertRaises(ValueError, server.validate_config)
        self.call(dict(self.data, rights=False), 422)
        self.call(dict(self.data, level="BEPC"), 422)
        self.call(dict(action="extractPaper", reference="https://dpfc-ci.net/unknown"), 422)
        self.call(dict(action="extract", filename="test.doc", data="!!"), 422)
        models = self.call(dict(action="list"))["sources"]
        self.assertGreaterEqual(len(models), 303)
        self.assertNotIn("text", models[0])
        self.call(dict(action="delete", id=models[0]["id"]), 422)

    def test_extract_and_generate(self):
        xml = "<document><p><t>" + self.data["text"] + "</t></p></document>"
        result = self.call(dict(action="extract", filename="test.docx",
                                data=base64.b64encode(docx(xml)).decode()))
        self.assertEqual(result["text"], self.data["text"])
        key = self.call(dict(self.data, **result))["id"]
        self.assertEqual(self.call(dict(action="read", id=key))["source"]["series"], "GC2")
        for mode in ("exercice", "devoir", "quiz", "jeu"):
            draft = self.call(dict(action="generate", ids=[key], count=2, mode=mode))["content"]
            server.validate(draft)
            self.assertEqual(draft["blocks"][-1]["type"], "summary")
        self.call(dict(action="generate", ids=[key, key], count=2, mode="quiz"), 422)
        self.call(dict(action="delete", id=key))
        self.call(dict(action="read", id=key), 422)

    def test_reviewer_required_before_distribution(self):
        path = "/api/lessons"
        key = self.call(self.data)["id"]
        doc = self.call(dict(action="generate", ids=[key], mode="jeu", count=1))["content"]
        req = dict(action="submit", id="", revision=0, content=doc, note="")
        row = self.call(req, path=path)
        self.assertEqual(self.call(None, role=None, path=path)["lessons"], [])
        req.update(action="publish", id=row["id"], revision=row["revision"])
        self.call(req, 403, path=path)
        self.call(req, role="reviewer", path=path)
        self.assertEqual(self.call(None, role=None, path=path)["lessons"][0]["content"], doc)
        live = next(s for s in self.call(dict(action="list"))["sources"] if s["id"].startswith("live:"))
        self.assertEqual(self.call(dict(action="read", id=live["id"]))["source"]["lesson"], doc)
