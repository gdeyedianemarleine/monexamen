"""Integration checks exercise the same HTTP transport as Flutter."""

import json
import secrets
import tempfile
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
import server


class AccountTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.addCleanup(setattr, server, "DB", server.DB)
        server.DB = folder.name + "/db.sqlite"
        http = server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)
        threading.Thread(target=http.serve_forever, daemon=True).start()
        self.addCleanup(http.server_close)
        self.addCleanup(http.shutdown)
        self.url = "http://127.0.0.1:" + str(http.server_port) + "/api/accounts"
        self.secret = secrets.token_urlsafe()

    def request(self, action, expect=200, token="", **values):
        body = dict(action=action, alias="Kouame_1", secret=self.secret)
        body.update(values)
        req = Request(
            self.url,
            json.dumps(body).encode(),
            {"Content-Type": "application/json", "Authorization": "Bearer " + token},
        )
        try:
            result = urlopen(req, timeout=8)
        except HTTPError as exc:
            result = exc
        with result:
            self.assertEqual(result.status, expect)
            return json.load(result)

    def test_cycle(self):
        created = self.request("register")
        self.request("register", 409, alias="kouame_1")
        self.request("login", 401, secret=secrets.token_urlsafe())
        other = self.request("login", alias="KOUAME_1")
        self.assertEqual(created["id"], other["id"])
        self.assertNotIn("code", other)
        self.assertEqual(
            self.request("session", token=other["token"])["alias"], "Kouame_1"
        )
        self.request("logout", token=other["token"])
        self.request("session", 401, token=other["token"])
        new = secrets.token_urlsafe()
        reset = self.request("recover", code=created["code"], secret=new)
        self.request("session", 401, token=created["token"])
        self.request("recover", 401, code=created["code"])
        self.request("login", 401)
        self.assertEqual(self.request("login", secret=new)["id"], created["id"])
        self.assertNotEqual(reset["code"], created["code"])
        with server.connect() as db:
            dump = "".join(db.iterdump())
            for text in (self.secret, new, reset["token"], reset["code"]):
                self.assertNotIn(text, dump)

    def test_validation_and_limiting(self):
        self.request("register", 400, alias="a@b.ci")
        self.request("register", 400, secret="abc")
        for _ in range(8):
            self.request("login", 401)
        self.request("login", 429)
