"""Optional integration tests. Each run uses a fresh, isolated Postgres schema."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import json
import os
import secrets
import unittest
from unittest.mock import patch

import accounts
import billing
import pg_store
import progress
import server
import support_api


@unittest.skipUnless(os.environ.get("TEST_DATABASE_URL"), "TEST_DATABASE_URL not set")
class PostgresTest(unittest.TestCase):
    def setUp(self):
        import psycopg
        from psycopg import sql

        url = os.environ["TEST_DATABASE_URL"]
        admin = psycopg.connect(url, autocommit=True)
        self.addCleanup(admin.close)
        name = "mission_test_" + secrets.token_hex(12)
        schema = sql.Identifier(name)
        admin.execute(sql.SQL("CREATE SCHEMA {}").format(schema))
        self.addCleanup(admin.execute, sql.SQL("DROP SCHEMA {} CASCADE").format(schema))
        self.url = psycopg.conninfo.make_conninfo(url, options="-c search_path=" + name)

    def connect(self):
        return pg_store.connect(self.url)

    def register(self, db):
        self.secret = secrets.token_urlsafe()
        self.identity = dict(alias="Alpha_I", secret=self.secret)
        self.user = accounts.authenticate(db, dict(action="register", **self.identity), "", "local")
        return "Bearer " + self.user["token"]

    def test_accounts_progress_and_tickets(self):
        with closing(self.connect()) as db, db:
            auth = self.register(db)
            cred = dict(self.identity, alias="alpha_i")
            with self.assertRaises(accounts.AccountError) as err:
                accounts.authenticate(db, dict(action="register", **cred), "", "local")
            self.assertEqual(err.exception.args[0], 409)
            second = accounts.authenticate(db, dict(action="login", **cred), "", "local")
            self.assertEqual(second["id"], self.user["id"])
            self.assertEqual(second["alias"], self.identity["alias"])
            req = dict(action="create", subject="Maths", message="Où est le test ? 100 %")
            ticket = support_api.handle(db, auth, req)["ticket"]
            self.assertIn("createdAt", ticket)
            request = dict(action="reply", id=ticket["id"], reply="Dans la leçon.")
            support_api.handle(db, "Bearer " + secrets.token_urlsafe(), request, "reviewer")
        with closing(self.connect()) as db, db:
            saved = support_api.handle(db, auth, {"action": "list"})["tickets"][0]
            self.assertEqual(saved["reply"], request["reply"])
            self.assertEqual(saved["message"], req["message"])
            self.assertIn("updatedAt", saved)

        def save(_):
            try:
                with closing(self.connect()) as db, db:
                    return progress.sync(db, auth, {"version": 0, "data": {}})["version"]
            except accounts.AccountError as exc:
                return exc.args[0]

        with ThreadPoolExecutor(2) as pool:
            self.assertEqual(sorted(pool.map(save, range(2))), [1, 409])
        with closing(self.connect()) as db, db:
            self.assertEqual(progress.sync(db, auth, None), dict(version=1, data={}))
            db.execute("DELETE FROM learners WHERE id=?", (self.user["id"],))
        with closing(self.connect()) as db, db:
            for table in ("progress", "support_tickets", "sessions"):
                self.assertEqual(db.execute(f"SELECT count(*) FROM {table}").fetchone()[0], 0)

    def test_schema_race_and_publication(self):
        def bootstrap(_):
            with closing(self.connect()) as db, db:
                return server.catalog(db, None)

        with ThreadPoolExecutor(3) as pool:
            self.assertEqual(list(pool.map(bootstrap, range(3))), [[], [], []])
        doc = json.loads((server.WEB / "example.json").read_text())
        req = dict(action="submit", content=doc, id="", revision=0, note="")
        with closing(self.connect()) as db, db:
            row = server.change(db, "author", req)
        self.assertNotIn("rowid", row)
        with self.assertRaises(server.Problem):
            with closing(self.connect()) as db, db:
                server.change(db, "reviewer", dict(req, id=row["id"], action="publish"))
        with closing(self.connect()) as db, db:
            self.assertEqual(server.catalog(db, None), [])
            pub = dict(req, action="publish", id=row["id"], revision=1)
            server.change(db, "reviewer", pub)
        with closing(self.connect()) as db, db:
            self.assertEqual(server.catalog(db, None), [dict(id=row["id"], version=1, content=doc)])
            self.assertEqual(len(server.catalog(db, "author")), 1)
            self.assertEqual(db.execute("SELECT count(*) FROM lesson_audit").fetchone()[0], 2)

    def test_billing_without_network(self):
        config = dict(apikey="dummy", site_id="123")
        checkout = "https://checkout.cinetpay.com/payment/example"
        with closing(self.connect()) as db, db, patch("billing._config", return_value=config):
            auth = self.register(db)
            req = dict(action="create", plan="7 jours")
            with patch("billing._post", return_value=dict(code="201", data={"payment_url": checkout})):
                order = billing.handle(db, req, auth)
            ref = order["ref"]
            self.assertEqual(order["orders"][0]["ref"], ref)
            self.assertEqual(order["orders"][0]["currency"], "XOF")
            data = dict(status="ACCEPTED", amount=500, currency="XOF", transaction_id=ref)
            with patch("billing._post", return_value=dict(code="00", data=data)):
                status = billing.handle(db, dict(action="verify", ref=ref), auth)
            self.assertTrue(status["active"])
            self.assertEqual(status["orders"][0]["status"], "ACCEPTED")

    def test_rollback_and_session_eviction(self):
        with closing(self.connect()) as db, patch("accounts.MAX_SESSIONS", 1):
            old = self.register(db)
            new = accounts.authenticate(db, dict(action="login", **self.identity), "", "local")
            with self.assertRaises(accounts.AccountError) as error:
                accounts.authenticate(db, {"action": "session"}, old, "local")
            self.assertEqual(error.exception.args[0], 401)
            with self.assertRaises(RuntimeError):
                with db:
                    db.execute("BEGIN IMMEDIATE")
                    db.execute("DELETE FROM learners WHERE id=?", (new["id"],))
                    raise RuntimeError("cancel")
            auth = "Bearer " + new["token"]
            info = accounts.authenticate(db, {"action": "session"}, auth, "local")
            self.assertEqual(info["id"], self.user["id"])
            with db:
                db.execute("BEGIN IMMEDIATE")
                db.execute("DELETE FROM sessions WHERE learner=?", (new["id"],))
            with self.assertRaises(accounts.AccountError):
                accounts.authenticate(db, {"action": "session"}, auth, "local")
