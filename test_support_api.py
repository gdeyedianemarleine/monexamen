"""Support ticket persistence, permissions, bounded queues and concurrent edits."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import secrets
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

from urllib.error import HTTPError
from urllib.request import Request, urlopen

from accounts import AccountError, authenticate
import test_accounts
from support_api import handle


class TicketTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "support.db"
        self.key = "Bearer " + secrets.token_urlsafe()
        # Use real account/session logic, replacing only the expensive KDF.
        with patch("accounts.derive", return_value=b"test"):
            self.owner = self.register("Alpha")
            self.other = self.register("Beta")

    def connect(self):
        db = sqlite3.connect(self.path, timeout=5)
        db.row_factory = sqlite3.Row
        return db

    def register(self, alias):
        with closing(self.connect()) as db:
            return authenticate(
                db,
                {"action": "register", "alias": alias, "secret": secrets.token_urlsafe()},
                "",
                "127.0.0.1",
            )

    def call(self, action, *, user=None, role=None, auth=None, **data):
        if auth is None:
            auth = self.key if role else "Bearer " + (user or self.owner)["token"]
        # Open a fresh connection on every call, including each worker thread.
        with closing(self.connect()) as db:
            return handle(db, auth, {"action": action, **data}, role)

    def create(self, **kwargs):
        return self.call(
            "create", subject="  Problème d’accès ", message="Cours\r\nindisponible", **kwargs
        )["ticket"]

    def expect_error(self, expected, *args, **kwargs):
        with self.assertRaises(AccountError) as caught:
            self.call(*args, **kwargs)
        self.assertEqual(caught.exception.args[0], expected)

    def test_lifecycle_and_isolation(self):
        self.assertEqual(self.call("queue", role="reviewer"), {"tickets": [], "more": False})
        ticket = self.create()
        self.assertEqual(
            set(ticket), {"id", "status", "subject", "message", "reply", "createdAt", "updatedAt"}
        )
        self.assertEqual(ticket["message"], "Cours\nindisponible")
        self.assertEqual(ticket["subject"], "Problème d’accès")
        self.assertEqual(ticket["status"], "open")
        self.assertEqual(ticket["reply"], "")
        self.assertEqual(ticket["createdAt"], ticket["updatedAt"])
        self.assertEqual(datetime.fromisoformat(ticket["createdAt"]).tzinfo, timezone.utc)
        self.assertEqual(self.call("list")["tickets"], [ticket])
        self.assertEqual(self.call("queue", role="reviewer")["tickets"], [ticket])
        self.assertEqual(self.call("list", user=self.other)["tickets"], [])
        tid = ticket["id"]
        self.expect_error(404, "delete", id=tid, user=self.other)
        self.expect_error(404, "delete", id="a" * 32)
        reply = self.call("reply", id=tid, reply="Réessayez maintenant.", role="reviewer")
        answer = reply["ticket"]
        self.assertEqual(answer["status"], "closed")
        self.assertEqual(answer["reply"], "Réessayez maintenant.")
        self.assertEqual(answer["createdAt"], ticket["createdAt"])
        self.assertGreaterEqual(answer["updatedAt"], answer["createdAt"])
        self.assertEqual(self.call("list")["tickets"], [answer])
        self.assertEqual(self.call("list", user=self.other)["tickets"], [])
        self.assertEqual(self.call("delete", id=tid), {"deleted": True})
        self.assertEqual(self.call("list")["tickets"], [])
        self.assertEqual(self.call("queue", role="reviewer")["tickets"], [])
        self.expect_error(404, "reply", id=tid, reply="Nouvel essai", role="reviewer")
        with closing(self.connect()) as db:
            dump = "\n".join(db.iterdump())
            for secret in (self.key, self.owner["token"], answer["reply"], ticket["subject"]):
                self.assertNotIn(secret, dump)

    def test_credentials_permissions_and_revocation(self):
        for key in ("", self.key, "Basic " + self.owner["token"]):
            self.expect_error(401, "list", auth=key)
        for role in (None, "author", "superadmin"):
            self.expect_error(403 if role else 401, "queue", role=role)
            self.expect_error(
                403 if role else 401, "reply", role=role, id="0" * 32, reply="Réponse"
            )
        self.expect_error(403, "list", role="reviewer")
        with closing(self.connect()) as db:
            with self.assertRaises(AccountError):
                handle(db, "", {"action": "queue", "role": "reviewer"})
            authenticate(db, {"action": "logout"}, "Bearer " + self.owner["token"], "")
        self.expect_error(401, "list")
        self.expect_error(401, "create", subject="Test", message="Message")
        with closing(self.connect()) as db, db:
            db.execute("UPDATE sessions SET expires=0")
        self.expect_error(401, "list", user=self.other)

    def test_strict_input(self):
        for action in (None, [], "update"):
            self.expect_error(400, action)
        self.expect_error(400, "list", learner=self.other["id"])
        self.expect_error(400, "create", subject="Sans message")
        self.expect_error(400, "create", subject="Test", message="Test", status="closed")
        for invalid in (False, [], "", "a" * 31, "z" * 32):
            self.expect_error(422, "delete", id=invalid)
        for invalid in (False, -1, 2**40, "0", 1.5):
            self.expect_error(422, "queue", role="reviewer", offset=invalid)
        for invalid in ("", None, 3, "a" * 101, "a\nb", "a\x00b"):
            self.expect_error(422, "create", subject=invalid, message="Texte")
        for invalid in ("  ", [], "é" * 2001, "\ud800", self.owner["token"], self.key):
            self.expect_error(422, "create", subject="Soutien", message=invalid)
        self.assertEqual(self.call("list")["tickets"], [])
        ticket = self.call("create", subject="é" * 100, message="é" * 2000)["ticket"]
        for invalid in (" ", "x" * 2001, self.key[7:]):
            self.expect_error(422, "reply", id=ticket["id"], role="reviewer", reply=invalid)
        self.assertEqual(self.call("list")["tickets"], [ticket])

    def test_queue_deletion_and_history_limit(self):
        with patch("support_api.HISTORY_LIMIT", 2), patch("support_api.PAGE_SIZE", 2):
            first = self.create()
            second = self.create()
            self.call("reply", role="reviewer", id=first["id"], reply="Merci.")
            self.expect_error(409, "create", subject="Autre", message="Suite")
            third = self.create(user=self.other)
            page = self.call("queue", role="reviewer")
            self.assertTrue(page["more"])
            self.assertEqual(page["tickets"], [second, third])
            last = self.call("queue", offset=2, role="reviewer")
            self.assertFalse(last["more"])
            self.assertEqual([t["id"] for t in last["tickets"]], [first["id"]])
            self.call("delete", id=second["id"])
            self.create()
            with closing(self.connect()) as db, db:
                db.execute("DELETE FROM learners WHERE id=?", (self.owner["id"],))
            self.assertEqual(self.call("queue", role="reviewer")["tickets"], [third])

    def test_concurrent_creation_and_reply(self):
        def create(_):
            try:
                self.create()
                return 200
            except AccountError as exc:
                return exc.args[0]

        def reply(text):
            try:
                self.call("reply", id=tid, reply=text, role="reviewer")
                return 200
            except AccountError as exc:
                return exc.args[0]

        with ThreadPoolExecutor(max_workers=4) as pool:
            self.assertEqual(sorted(pool.map(create, range(7))), [200] * 5 + [409] * 2)
            tickets = self.call("list")["tickets"]
            self.assertEqual(len(tickets), 5)
            tid = tickets[0]["id"]
            answers = ["Réponse A", "Réponse B"]
            statuses = list(pool.map(reply, answers))
            self.assertEqual(sorted(statuses), [200, 409])
        saved = next(t for t in self.call("list")["tickets"] if t["id"] == tid)
        self.assertEqual(saved["reply"], answers[statuses.index(200)])
        self.create()


class SupportHttpTest(unittest.TestCase):
    setUp = test_accounts.AccountTest.setUp
    account = test_accounts.AccountTest.request

    def post(self, token, action, expected=200, **fields):
        req = Request(
            self.url.replace("/accounts", "/support"),
            json.dumps(dict(action=action, **fields)).encode(),
            {"Content-Type": "application/json", "Authorization": "Bearer " + token},
        )
        try:
            response = urlopen(req, timeout=8)
        except HTTPError as error:
            response = error
        with response:
            self.assertEqual(response.status, expected)
            self.assertEqual(response.headers["Cache-Control"], "no-store")
            return json.load(response)

    def test_http_support_flow(self):
        author, reviewer = secrets.token_urlsafe(), secrets.token_urlsafe()
        with patch.dict(os.environ, MISSION_AUTHOR=author, MISSION_REVIEWER=reviewer):
            account = self.account("register")
            token = account["token"]
            self.post(token, "queue", 401)
            self.post(author, "queue", 403)
            self.post(reviewer, "list", 401)
            ticket = self.post(
                token, "create", subject="Aide", message="L’image est floue."
            )["ticket"]
            self.assertEqual(self.post(reviewer, "queue")["tickets"], [ticket])
            self.post(author, "reply", 403, id=ticket["id"], reply="Erreur")
            answered = self.post(
                reviewer, "reply", id=ticket["id"], reply="Essayez le mode plein écran."
            )["ticket"]
            self.assertEqual(answered["status"], "closed")
            self.assertEqual(self.post(token, "list")["tickets"], [answered])
            self.assertTrue(self.post(token, "delete", id=ticket["id"])["deleted"])
            self.assertEqual(self.post(reviewer, "queue")["tickets"], [])
            self.account("logout", token=token)
            self.post(token, "list", 401)
