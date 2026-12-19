"""Study profile, private activity history, HTTP contract and storage migration."""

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

from api.mission import route
import accounts
import pg_store
import privacy
import server
import study_api
import test_hardening
import test_pg_store

EMPTY = {"exam": "", "series": "", "results": []}
BAC = {"action": "set", "exam": "BAC", "series": "F1"}
BEPC = {"action": "set", "exam": "BEPC", "series": ""}
MARK = {
    "action": "result",
    "kind": "Exercices",
    "subject": "Mathématiques",
    "score": 7,
    "total": 10,
}


class StudyCases:
    def users(self):
        self.secret = secrets.token_urlsafe()
        self.enterContext(patch("accounts.derive", return_value=b"test"))
        self.owner = self.session("Alpha")
        self.other = self.session("Beta")

    def session(self, alias, action="register"):
        with closing(self.connect()) as db:
            data = dict(action=action, alias=alias, secret=self.secret)
            saved = accounts.authenticate(db, data, "", "local")
            return "Bearer " + saved["token"]

    def call(self, body=None, token=None):
        with closing(self.connect()) as db:
            return study_api.handle(
                db,
                self.owner if token is None else token,
                {"action": "get"} if body is None else body,
            )

    def denied(self, expected, body, token=None):
        with self.assertRaises(accounts.AccountError) as err:
            self.call(body, token)
        self.assertEqual(err.exception.args[0], expected)

    def test_per_account_history_and_profile_changes(self):
        self.assertEqual(self.call(), EMPTY)
        self.denied(409, MARK)
        self.assertEqual(self.call(BAC), dict(exam="BAC", series="F1", results=[]))
        result = self.call(MARK)["results"][0]
        self.assertEqual(
            set(result), {"exam", "series", "date", "kind", "subject", "score", "total"}
        )
        self.assertEqual(datetime.fromisoformat(result["date"]).tzinfo, timezone.utc)
        self.assertEqual(result["subject"], "Mathématiques")
        self.assertEqual(result["series"], "F1")
        self.assertEqual(result["exam"], "BAC")
        self.assertEqual(self.call(token=self.other), EMPTY)
        other_session = self.session("alpha", "login")
        self.assertEqual(self.call(BEPC, other_session)["results"], [result])
        for kind in ("Devoirs", "Interrogations", "Jeux", "Examens blancs"):
            new = self.call(dict(MARK, kind=kind, score=0), other_session)
            self.assertEqual(new["results"][0]["kind"], kind)
            self.assertEqual(new["results"][0]["series"], "")
            self.assertEqual(new["results"][0]["exam"], "BEPC")
            self.assertEqual(new["results"][-1], result)
        self.assertEqual(self.call(), new)
        self.assertEqual(self.call(token=self.other), EMPTY)

    def test_validation_and_expiry(self):
        for invalid in (
            [],
            {},
            {"action": []},
            {"action": "erase"},
            dict(BAC, user="Beta"),
            dict(MARK, date="today"),
            {"action": "set", "exam": "BAC"},
        ):
            self.denied(400, invalid)
        for invalid in (
            dict(BAC, exam=""),
            dict(BAC, series=""),
            dict(BAC, series=False),
            dict(BAC, series="G3"),
            dict(BAC, series=["A"]),
            dict(BEPC, series="A"),
            dict(BEPC, exam="bac"),
        ):
            self.denied(422, invalid)
        self.assertEqual(self.call(), EMPTY)
        for series in (
            "A",
            "A1",
            "A2",
            "B",
            "C",
            "D",
            "E",
            "F",
            "F1",
            "F2",
            "F3",
            "F4",
            "G1",
            "G2",
            "GC2",
        ):
            self.assertEqual(self.call(dict(BAC, series=series))["series"], series)
        for overrides in (
            {"score": -1},
            {"score": True},
            {"score": 1.5},
            {"score": 11},
            {"total": 0},
            {"total": 2**31},
            {"total": True},
            {"total": "10"},
            {"subject": None},
            {"subject": "  "},
            {"subject": "s" * 121},
            {"subject": "x\ny"},
            {"subject": "a\x00b"},
            {"subject": "\ud800"},
            {"kind": "Examen"},
            {"kind": []},
        ):
            self.denied(422, dict(MARK, **overrides))
        self.assertEqual(self.call()["results"], [])
        for body in ({"action": "get"}, BAC, MARK):
            self.denied(401, body, "")
            self.denied(401, body, self.owner.replace("Bearer", "Basic"))
        with closing(self.connect()) as db, db:
            db.execute("UPDATE sessions SET expires=0")
        self.denied(401, MARK)
        self.denied(401, {"action": "get"})

    def test_serialized_appends_and_retention_per_learner(self):
        self.call(BEPC)
        self.call(BAC, self.other)
        keep = self.call(MARK, self.other)
        with ThreadPoolExecutor(4) as pool:
            snapshots = list(
                pool.map(lambda n: self.call(dict(MARK, score=n)), range(4))
            )
        self.assertEqual(sorted(len(s["results"]) for s in snapshots), [1, 2, 3, 4])
        self.assertEqual(
            sorted(r["score"] for r in self.call()["results"]), [0, 1, 2, 3]
        )
        with patch.object(study_api, "HISTORY_LIMIT", 4):
            saved = self.call(dict(MARK, score=10, subject="  Français  "))
            self.assertEqual(len(saved["results"]), 4)
            self.assertEqual(saved["results"][0]["subject"], "Français")
        self.assertEqual(self.call(), saved)
        self.assertEqual(self.call(token=self.other), keep)

    def test_profile_erasure_is_atomic_and_scoped(self):
        self.call(BAC)
        self.call(BEPC, self.other)
        keep = self.call(MARK, self.other)
        current = self.call(MARK)
        with self.assertRaises(RuntimeError):
            with closing(self.connect()) as db, db:
                db.execute("BEGIN IMMEDIATE")
                uid = accounts.authenticate(db, {"action": "session"}, self.owner, "")[
                    "id"
                ]
                study_api.erase(db, uid)
                raise RuntimeError("rollback")
        self.assertEqual(self.call(), current)
        with closing(self.connect()) as db, db:
            privacy.erase(db, self.owner, dict(action="erase", secret=self.secret))
        self.denied(401, {"action": "get"})
        self.assertEqual(self.call(token=self.other), keep)
        self.assertEqual(self.call(token=self.session("Alpha")), EMPTY)
        with closing(self.connect()) as db:
            for table in ("study_profiles", "study_results"):
                self.assertEqual(
                    db.execute(f"SELECT count(*) FROM {table}").fetchone()[0], 1
                )


class StudySQLite(StudyCases, unittest.TestCase):
    def setUp(self):
        temp = self.enterContext(tempfile.TemporaryDirectory())
        self.path = Path(temp) / "study.sqlite"
        self.users()

    def connect(self):
        db = sqlite3.connect(self.path)
        db.row_factory = sqlite3.Row
        return db


@unittest.skipUnless(os.getenv("TEST_DATABASE_URL"), "TEST_DATABASE_URL not set")
class StudyPostgres(StudyCases, unittest.TestCase):
    connect = test_pg_store.PostgresTest.connect

    def setUp(self):
        test_pg_store.PostgresTest.setUp(self)
        self.users()


@unittest.skipUnless(os.getenv("TEST_DATABASE_URL"), "TEST_DATABASE_URL not set")
class StudyMigration(unittest.TestCase):
    setUp = test_pg_store.PostgresTest.setUp
    connect = test_pg_store.PostgresTest.connect

    def test_v2_upgrade_keeps_existing_profiles(self):
        import psycopg

        with psycopg.connect(self.url) as db:
            db.execute(pg_store._SCHEMA)
            db.execute(pg_store._SCHEMA_V2)
            db.execute(
                "INSERT INTO learners VALUES (%s,%s,%s,%s,%s)",
                ("legacy", "OldName", b"salt", b"hash", b"code"),
            )
            db.execute("INSERT INTO progress VALUES ('legacy',7,'{}')")

        def check(_):
            with closing(self.connect()) as db:
                row = db.execute(
                    """SELECT alias,version FROM learners JOIN progress ON learners.id=progress.learner
                       WHERE learners.id=?""",
                    ("legacy",),
                ).fetchone()
                self.assertEqual(tuple(row), ("OldName", 7))
                self.assertEqual(
                    db.execute("SELECT count(*) FROM study_profiles").fetchone()[0], 0
                )
                self.assertEqual(
                    db.execute("SELECT count(*) FROM study_results").fetchone()[0], 0
                )

        with ThreadPoolExecutor(3) as pool:
            list(pool.map(check, range(3)))


class StudyHttp(unittest.TestCase):
    setUp = test_hardening.HardeningTests.setUp
    request = test_hardening.HardeningTests.request

    def test_authenticated_http_and_vercel_route(self):
        config = json.loads((server.WEB.parent / "vercel.json").read_text())
        mapping = next(
            item for item in config["rewrites"] if item["source"] == "/api/study"
        )
        self.assertEqual(route(mapping["destination"]), "/api/study")
        self.assertEqual(route("/api/study"), "/api/study")
        self.request("/api/study", "GET", expect=404)
        self.request("/api/study", "POST", json.dumps(BAC), 401)
        info = self.request(
            "/api/accounts",
            "POST",
            json.dumps(
                dict(action="register", alias="Private", secret=secrets.token_urlsafe())
            ),
        )
        auth = "Bearer " + info["token"]

        def post(body, status=200):
            return self.request(
                "/api/study", "POST", json.dumps(body), status, Authorization=auth
            )

        self.assertEqual(post({"action": "get"}), EMPTY)
        post(MARK, 409)
        post(dict(BAC, series=""), 422)
        post(BAC)
        saved = post(MARK)
        self.assertEqual(post({"action": "get"}), saved)
        post(dict(MARK, subject="x" * 5000), 413)
        self.request(
            "/api/accounts",
            "POST",
            json.dumps({"action": "logout"}),
            Authorization=auth,
        )
        post({"action": "get"}, 401)
