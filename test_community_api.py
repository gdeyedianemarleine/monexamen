"""Community authorization and lifecycle on SQLite and isolated PostgreSQL."""

from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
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

import accounts
import community_api as api
import pg_store
import progress
import test_accounts
import test_pg_store


class CommunityCases:
    def test_publish_submit_grade_access_limits(self):
        cid = self.group()
        self.join(cid, "Child")
        self.join(cid, "Other")
        self.join(cid, "Teacher", "teacher")
        fields = dict(id=cid, category="exam", title="Calcul", prompt="2 + 3 ?", due=0)
        self.denied(403, "Child", "publishTask", **fields)
        self.denied(422, "Owner", "publishTask", **{**fields, "due": 1})
        view = self.request("Teacher", "publishTask", **fields)
        tid = view["selected"]
        self.denied(409, "Teacher", "publishTask", **fields)
        self.denied(404, "Friend", "taskView", id=tid)
        self.denied(404, "Friend", "work", id=cid)
        self.denied(403, "Owner", "submitPaper", id=tid, answer="5")
        self.denied(422, "Child", "submitPaper", id=tid, answer="x" * 1501)
        paper = self.request("Child", "submitPaper", id=tid, answer="cinq")["papers"][0]
        self.denied(409, "Child", "submitPaper", id=tid, answer="6")
        student = self.request("Other", "taskView", id=tid)
        self.assertEqual(student["papers"], [])
        self.assertEqual(student["tasks"][0]["submitted"], 0)
        grade = dict(id=paper["id"], score=20, note="Très bien")
        self.denied(403, "Other", "gradePaper", **grade)
        self.denied(422, "Teacher", "gradePaper", **{**grade, "score": 21})
        self.request("Owner", "gradePaper", **grade)
        self.denied(409, "Teacher", "gradePaper", **grade)
        self.assertEqual(
            self.request("Child", "taskView", id=tid)["papers"][0]["score"], 20
        )
        self.request("Teacher", "closeTask", id=tid)
        self.denied(409, "Other", "submitPaper", id=tid, answer="4")
        admin = self.request("Admin", "admin")
        self.assertEqual(admin["teaching"]["grades"], 1)
        self.assertNotIn("cinq", str(admin))
        self.assertNotIn("Très bien", str(admin))
        member = self.request("Child")["classes"][0]["members"][0]["id"]
        self.request("Child", "removeMember", id=member)
        self.assertEqual(self.request("Teacher", "taskView", id=tid)["papers"], [])
        self.denied(404, "Child", "taskView", id=tid)
        self.assertEqual(self.request("Admin", "admin")["teaching"]["grades"], 0)
        self.request("Owner", "deleteClass", id=cid)
        self.assertEqual(self.request("Admin", "admin")["teaching"]["tasks"], 0)

    def test_class_ownership_and_parent_goal(self):
        cid = self.group()
        self.join(cid, "Teacher", "teacher")
        self.join(cid, "Child")
        fields = dict(id=cid, school="Lycée", name="Tle C")
        self.denied(404, "Teacher", "renameClass", **fields)
        self.request("Owner", "renameClass", **fields)
        self.assertEqual(self.request("Child")["classes"][0]["name"], "Tle C")
        tid = self.request(
            "Owner",
            "publishTask",
            id=cid,
            category="lesson",
            title="Leçon",
            prompt="Lire.",
            due=0,
        )["selected"]
        self.denied(403, "Teacher", "deleteTask", id=tid)
        self.denied(409, "Child", "submitPaper", id=tid, answer="4")
        self.request("Owner", "deleteTask", id=tid)
        link = self.family()["id"]
        self.denied(403, "Child", "proposeGoal", id=link, target=2)
        self.request("Guard", "proposeGoal", id=link, target=30)
        self.assertEqual(self.request("Friend")["goals"], [])
        self.denied(403, "Guard", "answerGoal", id=link, accept=True)
        self.request("Child", "answerGoal", id=link, accept=False)
        self.assertEqual(self.request("Guard")["goals"][0]["state"], "declined")
        self.request("Child", "removeGoal", id=link)
        self.request("Guard", "proposeGoal", id=link, target=5)
        self.request("Child", "answerGoal", id=link, accept=True)
        self.request("Guard", "unlink", id=link)
        self.assertEqual(self.request("Child")["goals"], [])

    def users(self):
        self.auth = {}
        self.ids = {}
        with closing(self.connect()) as db, db, patch(
            "accounts.derive", return_value=b"test"
        ):
            for name in ("Child", "Guard", "Other", "Owner", "Teacher", "Friend"):
                account = accounts.authenticate(
                    db,
                    dict(action="register", alias=name, secret=secrets.token_urlsafe()),
                    "",
                    "local",
                )
                self.auth[name] = "Bearer " + account["token"]
                self.ids[name] = account["id"]

    def request(self, alias, action="summary", **fields):
        role = "reviewer" if alias == "Admin" else None
        with closing(self.connect()) as db:
            return api.handle(
                db, self.auth.get(alias, ""), dict(action=action, **fields), role
            )

    def denied(self, status, *args, **fields):
        with self.assertRaises(accounts.AccountError) as caught:
            self.request(*args, **fields)
        self.assertEqual(caught.exception.args[0], status)

    def add_progress(self):
        question = dict(
            subject="Maths",
            topic="Privé",
            level="BAC",
            exam="BAC",
            text="Secret",
            minutes=1,
            options=["A", "B"],
            steps=["secret", "y", "z"],
            answers=[0],
        )
        attempts = [
            dict(
                item=question,
                date="2026-02-01",
                seconds=10,
                correct=(n == 0),
                help=False,
                picks=[n],
            )
            for n in (0, 1)
        ]
        snapshot = dict(
            schema=1,
            diagnostic=[],
            quizzes={},
            attempts=attempts,
            pages={},
            results=[
                dict(
                    title="Secret",
                    subject="Maths",
                    exam="BAC",
                    points=1,
                    max=2,
                    date="2026-01-01",
                )
            ],
            exams=[
                dict(label="Secret", answers=["1", "2"], expected=[1, 2], seconds=30)
            ],
        )
        with closing(self.connect()) as db, db:
            progress.sync(db, self.auth["Child"], dict(version=0, data=snapshot))

    def family(self):
        key = self.request("Child", "parentCode")["code"]
        return self.request("Guard", "linkParent", code=key)["children"][0]

    def group(self, owner="Owner", name="Tle F"):
        classes = self.request(owner, "createClass", school="École", name=name)[
            "classes"
        ]
        return next(g["id"] for g in classes if g["name"] == name)

    def join(self, cid, user, kind="student"):
        invite = self.request("Owner", "classCode", id=cid, kind=kind)
        self.assertEqual(invite["code"][0], kind[0].upper())
        return self.request(user, "joinClass", code=invite["code"])["classes"][0]

    def test_parent_consent_and_report(self):
        self.assertEqual(self.request("Child")["parents"], [])
        key = self.request("Child", "parentCode")["code"]
        self.assertEqual(len(key), 16)
        self.assertEqual(key[0], "P")
        self.denied(409, "Child", "linkParent", code=key)
        self.denied(404, "Other", "joinClass", code=key)
        result = self.request("Guard", "linkParent", code=key)
        self.denied(404, "Other", "linkParent", code=key)
        child = result["children"][0]
        self.assertEqual(child["alias"], "Child")
        self.assertEqual(
            child["report"], dict(attempts=0, correct=0, results=0, exams=0)
        )
        self.add_progress()
        summary = self.request("Guard")
        self.assertEqual(
            summary["children"][0]["report"],
            dict(attempts=2, correct=1, results=1, exams=1),
        )
        for secret in ("Secret", "Maths", "Privé", self.ids["Child"], key):
            self.assertNotIn(secret, json.dumps(summary, ensure_ascii=False))
        self.assertEqual(
            self.request("Child")["parents"], [dict(alias="Guard", id=child["id"])]
        )
        self.denied(404, "Other", "unlink", id=child["id"])
        self.request("Child", "unlink", id=child["id"])
        self.assertEqual(self.request("Guard")["children"], [])
        second = self.family()
        self.request("Guard", "unlink", id=second["id"])
        self.assertEqual(self.request("Child")["parents"], [])

    def test_report_is_not_copied_after_progress_deletion(self):
        self.add_progress()
        self.family()
        group = self.group()
        self.join(group, "Child")
        with closing(self.connect()) as db, db:
            progress.sync(db, self.auth["Child"], dict(version=1, data={}))
        empty = dict(attempts=0, correct=0, results=0, exams=0)
        self.assertEqual(self.request("Guard")["children"][0]["report"], empty)
        members = self.request("Owner")["classes"][0]["members"]
        self.assertEqual(
            next(m["report"] for m in members if m["role"] == "student"), empty
        )
        now = self.request("Admin", "admin")["audit"][0]["at"]
        with patch("time.time", return_value=now + api.AUDIT_TTL + 1):
            self.assertEqual(self.request("Admin", "admin")["audit"], [])

    def test_code_expiry_rotation_and_revocation(self):
        old = self.request("Child", "parentCode")["code"]
        new = self.request("Child", "parentCode")["code"]
        self.denied(404, "Guard", "linkParent", code=old)
        self.request("Child", "cancelParentCode")
        self.denied(404, "Guard", "linkParent", code=new)
        invite = self.request("Child", "parentCode")
        with patch("time.time", return_value=invite["expires"]):
            self.denied(404, "Guard", "linkParent", code=invite["code"])
        with closing(self.connect()) as db:
            digests = list(db.execute("SELECT digest FROM community_invites"))
            self.assertEqual(digests[0][0], accounts.digest(invite["code"]).hex())
        self.assertNotIn(invite["code"], json.dumps(self.request("Admin", "admin")))

    def test_single_use_across_connections(self):
        key = self.request("Child", "parentCode")["code"]

        def join(alias):
            try:
                self.request(alias, "linkParent", code=key)
                return 200
            except accounts.AccountError as exc:
                return exc.args[0]

        with ThreadPoolExecutor(2) as pool:
            self.assertEqual(sorted(pool.map(join, ["Guard", "Other"])), [200, 404])
        self.assertEqual(len(self.request("Child")["parents"]), 1)

    def test_class_isolation_and_revocation(self):
        self.add_progress()
        cid = self.group()
        self.group(owner="Other")
        self.denied(404, "Other", "classCode", id=cid, kind="teacher")
        self.denied(404, "Other", "deleteClass", id=cid)
        group = self.join(cid, "Child")
        self.assertEqual(group["role"], "student")
        self.assertEqual(len(group["members"]), 1)
        self.assertNotIn("report", group["members"][0])
        self.join(cid, "Friend")
        teacher = self.join(cid, "Teacher", "teacher")
        self.assertEqual(teacher["role"], "teacher")
        self.assertEqual(self.request("Child")["classes"], [group])
        users = {m["alias"]: m for m in teacher["members"]}
        self.assertEqual(set(users), {"Child", "Friend", "Owner", "Teacher"})
        self.assertEqual(users["Child"]["report"]["correct"], 1)
        self.assertNotIn("report", users["Teacher"])
        self.assertNotIn("report", users["Owner"])
        self.assertNotIn("Secret", json.dumps(teacher))
        for alias in ("Child", "Teacher", "Other"):
            self.denied(404, alias, "removeMember", id=users["Friend"]["id"])
            self.denied(404, alias, "classCode", id=cid, kind="student")
        self.denied(404, "Owner", "removeMember", id=users["Owner"]["id"])
        self.request("Owner", "removeMember", id=users["Teacher"]["id"])
        self.assertEqual(self.request("Teacher")["classes"], [])
        self.request("Child", "removeMember", id=users["Child"]["id"])
        self.assertEqual(self.request("Child")["classes"], [])
        invite = self.request("Owner", "classCode", id=cid, kind="student")
        self.request("Owner", "cancelClassCode", id=cid, kind="student")
        self.denied(404, "Child", "joinClass", code=invite["code"])
        invite = self.request("Owner", "classCode", id=cid, kind="teacher")
        self.request("Owner", "deleteClass", id=cid)
        self.denied(404, "Child", "joinClass", code=invite["code"])
        self.assertEqual(self.request("Friend")["classes"], [])
        self.assertEqual(len(self.request("Other")["classes"]), 1)

    def test_administration_scope(self):
        link = self.family()["id"]
        cid = self.group()
        self.join(cid, "Child")
        self.join(cid, "Teacher", "teacher")
        self.group(name="Tle G")
        with patch.object(api, "PAGE", 1):
            summary = self.request("Admin", "admin")
            self.assertTrue(summary["more"])
            self.assertFalse(self.request("Admin", "admin", offset=1)["more"])
        self.assertEqual(summary["accounts"], 6)
        self.assertEqual(summary["links"], 1)
        self.assertEqual(summary["classCount"], 2)
        self.assertEqual(summary["classes"][0]["teachers"], 1)
        self.assertEqual(summary["classes"][0]["students"], 1)
        self.assertEqual(summary["families"], [{"id": link}])
        self.assertNotIn("Child", json.dumps(summary))
        self.assertNotIn("report", json.dumps(summary))
        self.denied(401, "Owner", "adminDelete", id=cid)
        self.denied(401, "Guard", "adminRevoke", id=link)
        self.denied(403, "Admin", "summary")
        with closing(self.connect()) as db:
            with self.assertRaises(accounts.AccountError):
                api.handle(db, "", {"action": "admin"}, "author")
        self.request("Admin", "adminRevoke", id=link)
        current = self.request("Admin", "adminDelete", id=cid)
        self.assertEqual(current["audit"][0]["action"], "adminDelete")
        self.assertEqual(current["links"], 0)
        self.assertEqual(current["classCount"], 1)
        self.assertEqual(self.request("Guard")["children"], [])
        self.assertEqual(self.request("Teacher")["classes"], [])

    def test_erasure_is_atomic(self):
        with closing(self.connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            api.erase(db, "missing")
        self.family()
        cid = self.group()
        self.join(cid, "Child")
        key = self.request("Child", "parentCode")["code"]
        with self.assertRaises(RuntimeError):
            with closing(self.connect()) as db, db:
                db.execute("BEGIN IMMEDIATE")
                api.erase(db, self.ids["Child"])
                raise RuntimeError("rollback")
        self.assertEqual(len(self.request("Guard")["children"]), 1)
        with closing(self.connect()) as db, db:
            db.execute("BEGIN IMMEDIATE")
            api.erase(db, self.ids["Child"])
        self.assertEqual(self.request("Guard")["children"], [])
        self.assertEqual(len(self.request("Owner")["classes"][0]["members"]), 1)
        self.denied(404, "Guard", "linkParent", code=key)
        self.join(cid, "Other")
        with closing(self.connect()) as db, db:
            db.execute("DELETE FROM learners WHERE id=?", (self.ids["Owner"],))
        self.assertEqual(self.request("Other")["classes"], [])

    def test_reject_forged_fields_and_limits(self):
        self.denied(401, "Anonymous")
        self.denied(400, "Child", [])
        self.denied(400, "Child", "summary", role="reviewer")
        self.denied(400, "Child", "summary", learner=self.ids["Owner"])
        self.denied(422, "Admin", "admin", offset=True)
        self.denied(422, "Child", "classCode", kind="owner", id="a" * 32)
        self.denied(422, "Guard", "linkParent", code=[])
        for invalid in ("", " ", "a" * 81, "a\nb", None, ["x"], self.auth["Child"]):
            self.denied(422, "Child", "createClass", school=invalid, name="Classe")
        for i in range(5):
            self.group(name=f"Classe {i}")
        self.denied(409, "Owner", "createClass", school="École", name="Classe 6")

    def test_session_revocation_and_duplicate_enrollment(self):
        cid = self.group()
        self.join(cid, "Child")
        key = self.request("Owner", "classCode", id=cid, kind="teacher")["code"]
        self.denied(409, "Child", "joinClass", code=key)
        self.assertEqual(self.request("Child")["classes"][0]["role"], "student")
        teacher = self.request("Teacher", "joinClass", code=key)
        self.assertEqual(teacher["classes"][0]["role"], "teacher")
        with closing(self.connect()) as db:
            accounts.authenticate(db, {"action": "logout"}, self.auth["Teacher"], "")
        self.denied(401, "Teacher")
        self.denied(401, "Teacher", "createClass", school="Test", name="Classe")
        self.assertEqual(self.request("Admin", "admin")["classCount"], 1)


class SQLiteCommunity(CommunityCases, unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.path = Path(folder.name) / "school.db"
        self.users()

    def connect(self):
        db = sqlite3.connect(self.path)
        db.row_factory = sqlite3.Row
        return db


@unittest.skipUnless(os.getenv("TEST_DATABASE_URL"), "TEST_DATABASE_URL not set")
class PostgresCommunity(CommunityCases, unittest.TestCase):
    connect = test_pg_store.PostgresTest.connect

    def setUp(self):
        test_pg_store.PostgresTest.setUp(self)
        self.users()


@unittest.skipUnless(os.getenv("TEST_DATABASE_URL"), "TEST_DATABASE_URL not set")
class CommunityMigration(unittest.TestCase):
    setUp = test_pg_store.PostgresTest.setUp
    connect = test_pg_store.PostgresTest.connect

    def test_upgrade_from_v1_keeps_old_rows(self):
        import psycopg

        with psycopg.connect(self.url) as raw:
            raw.execute(pg_store._SCHEMA)
            raw.execute(
                "INSERT INTO learners VALUES (%s,%s,%s,%s,%s)",
                ("old", "Existing", b"a", b"b", b"c"),
            )
        with closing(self.connect()) as db, db:
            admin = api.handle(db, "", {"action": "admin"}, "reviewer")
            self.assertEqual(admin["accounts"], 1)
            self.assertEqual(admin["classCount"], 0)
            self.assertEqual(
                db.execute("SELECT count(*) FROM genius_transactions").fetchone()[0], 0
            )
            self.assertEqual(
                db.execute("SELECT count(*) FROM genius_deliveries").fetchone()[0], 0
            )
        with closing(self.connect()) as db:
            self.assertEqual(
                db.execute("SELECT alias FROM learners").fetchone()[0], "Existing"
            )


class CommunityHTTP(unittest.TestCase):
    setUp = test_accounts.AccountTest.setUp
    register = test_accounts.AccountTest.request

    def post(self, token, action, status=200, **values):
        request = Request(
            self.url.replace("/accounts", "/community"),
            json.dumps(dict(action=action, **values)).encode(),
            {
                "Authorization": "Bearer " + token,
                "Content-Type": "application/json",
                "X-Forwarded-Proto": "https",
            },
        )
        try:
            response = urlopen(request, timeout=7)
        except HTTPError as exc:
            response = exc
        with response:
            self.assertEqual(response.status, status)
            self.assertEqual(response.headers["Cache-Control"], "no-store")
            return json.load(response)

    def test_http_admin_role(self):
        admin, reviewer = secrets.token_urlsafe(), secrets.token_urlsafe()
        with patch.dict(
            os.environ,
            MISSION_MODE="local",
            MISSION_LIVE="0",
            MISSION_REVIEWER=reviewer,
            MISSION_ADMIN=admin,
        ):
            user = self.register("register")["token"]
            self.post(user, "createClass", school="École", name="Classe A")
            self.assertEqual(self.post(reviewer, "admin")["classCount"], 1)
            origin = self.url.split("/api")[0].replace("http:", "https:")
            with patch.dict(
                os.environ,
                MISSION_MODE="controlled",
                MISSION_LIVE="1",
                MISSION_ORIGIN=origin,
                DATABASE_URL="",
            ):
                self.post(reviewer, "admin", 401)
                self.post(user, "admin", 401)
                self.post(admin, "summary", 401)
                entry = self.post(admin, "admin")["classes"][0]
                self.assertEqual(entry["name"], "Classe A")
                self.post(admin, "adminDelete", id=entry["id"])
                self.assertEqual(self.post(user, "summary")["classes"], [])
