"""Local service configuration, audit, resource limits and progress transport."""

import io
import json
import os
import secrets
import tempfile
import threading
import unittest
from contextlib import closing, redirect_stderr
from http.client import HTTPConnection
from unittest.mock import patch, Mock

import accounts
import server


class HardeningTests(unittest.TestCase):
    def setUp(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        self.enterContext(patch.object(server, "DB", folder + "/data.sqlite"))
        self.enterContext(patch.object(server, "budget", server.RequestBudget()))
        self.environment = dict(
            MISSION_AUTHOR=secrets.token_hex(24),
            MISSION_REVIEWER=secrets.token_hex(24),
            MISSION_MODE="controlled",
            MISSION_DB=server.DB,
            MISSION_PORT="8765",
            MISSION_ORIGIN="https://school.test",
        )
        self.enterContext(patch.dict(os.environ, self.environment))
        self.service = server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)
        threading.Thread(
            target=self.service.serve_forever,
            kwargs={"poll_interval": 0.03},
            daemon=True,
        ).start()
        self.addCleanup(self.service.server_close)
        self.addCleanup(self.service.shutdown)

    def request(self, path, method="GET", data=None, expect=200, **extra):
        headers = {
            "Host": "school.test",
            "X-Forwarded-Proto": "https",
            "Origin": "https://school.test",
            "Content-Type": "application/json",
            **extra,
        }
        with closing(
            HTTPConnection("127.0.0.1", self.service.server_port, timeout=4)
        ) as client:
            client.request(method, path, data, headers)
            response = client.getresponse()
            self.assertEqual(response.status, expect)
            self.assertEqual(response.headers["Cache-Control"], "no-store")
            self.assertEqual(response.headers["X-Content-Type-Options"], "nosniff")
            self.assertTrue(response.headers["Strict-Transport-Security"])
            self.assertRegex(response.headers["X-Request-ID"], r"^[0-9a-f]{32}$")
            if expect == 429:
                self.assertTrue(response.headers["Retry-After"])
            return json.load(response)

    def test_config_must_be_explicit(self):
        self.assertEqual(server.validate_config(), 8765)
        for name, value in [
            ("MISSION_MODE", "other"),
            ("MISSION_AUTHOR", "short"),
            ("MISSION_REVIEWER", self.environment["MISSION_AUTHOR"]),
            ("MISSION_ORIGIN", "http://school.test"),
            ("MISSION_ORIGIN", "https://school.test/app/"),
            ("MISSION_DB", "test.sqlite"),
            ("MISSION_DB", str(server.WEB / "public.sqlite")),
            ("MISSION_PORT", "99999"),
        ]:
            with self.subTest(name=name), patch.dict(os.environ, {name: value}):
                self.assertRaises(ValueError, server.validate_config)

    def test_proxy_and_origin(self):
        self.assertEqual(self.request("/healthz"), {"status": "ok"})
        for extra in (
            {"Host": "wrong.test"},
            {"X-Forwarded-Proto": "http"},
            {"Origin": "https://another.test"},
            {"Sec-Fetch-Site": "cross-site"},
        ):
            self.request("/api/lessons", expect=403, **extra)
        self.request("/api/lessons", expect=400, **{"X-Real-IP": "not-an-address"})

    def test_requests_and_logs(self):
        key = secrets.token_hex()
        stream = io.StringIO()
        with redirect_stderr(stream):
            self.request("/api/lessons", expect=401, Authorization="Bearer " + key)
            self.request(
                "/api/accounts",
                "POST",
                json.dumps({"action": "login", "secret": key, "alias": "!"}),
                400,
            )
            self.request("/unknown?token=" + key, expect=404)
        self.assertNotIn(key, stream.getvalue())
        entries = [json.loads(l) for l in stream.getvalue().splitlines()]
        self.assertEqual([e["status"] for e in entries], [401, 400, 404])
        for row in entries:
            self.assertEqual(set(row), {"time", "request_id", "operation", "status"})

    def test_json_limits(self):
        for content in [
            b"[]",
            b'{"action":null,"action":"login"}',
            b'{"secret":"\\udfff"}',
            b'{"alias":NaN}',
        ]:
            self.request("/api/accounts", "POST", content, 400)
        self.request("/api/accounts", "POST", b" " * 4097, 413)
        self.request(
            "/api/accounts", "POST", b"{}", 415, **{"Content-Type": "text/plain"}
        )

    def test_progress_transport(self):
        sync = Mock(return_value={"revision": 1})
        with patch.dict("sys.modules", {"progress": Mock(sync=sync)}):
            self.request("/api/progress")
            self.assertEqual(sync.call_args.args[1:], ("", None))
            token = "Bearer " + secrets.token_urlsafe()
            self.request("/api/progress", "PUT", b'{"revision":0}', Authorization=token)
            self.assertEqual(sync.call_args.args[1:], (token, {"revision": 0}))
            self.request("/api/progress", "PUT", b"[]", 400)
            self.request(
                "/api/progress",
                "PUT",
                b"{}",
                413,
                **{"Content-Length": str(256 * 1024 + 1)}
            )
            self.assertEqual(sync.call_count, 2)
            sync.side_effect = accounts.AccountError(401, "Connexion requise.")
            self.request("/api/progress", expect=401)

    def test_audit_committed_with_version(self):
        request = dict(
            action="save",
            id="",
            revision=0,
            content=json.loads((server.WEB / "example.json").read_text()),
            note="",
        )
        headers = {"Authorization": "Bearer " + self.environment["MISSION_AUTHOR"]}
        r = self.request("/api/lessons", "POST", json.dumps(request), **headers)
        request.update(id=r["id"])
        self.request("/api/lessons", "POST", json.dumps(request), 409, **headers)
        with closing(server.connect()) as db:
            log = db.execute(
                "SELECT role,action,lesson,version,revision FROM lesson_audit"
            ).fetchall()
            self.assertEqual(
                [tuple(r) for r in log], [("author", "save", request["id"], 1, 1)]
            )

    def test_limits_are_scoped(self):
        with patch("server.time.monotonic", return_value=server.budget.start + 1):
            for _ in range(12):
                server.budget.consume("127.0.0.1", "invalid_role", 12)
            self.request("/api/lessons", expect=429, Authorization="Bearer invalid")
            self.request(
                "/api/lessons",
                Authorization="Bearer " + self.environment["MISSION_REVIEWER"],
            )

    def test_oldest_session_evicted(self):
        with closing(server.connect()) as db, patch.object(accounts, "MAX_SESSIONS", 1):
            body = dict(
                action="register", alias="TestUser", secret=secrets.token_urlsafe()
            )
            first = accounts.authenticate(db, body, "", "127.0.0.1")
            second = accounts.authenticate(
                db, dict(body, action="login"), "", "127.0.0.1"
            )
            session = {"action": "session"}
            self.assertRaises(
                accounts.AccountError,
                accounts.authenticate,
                db,
                session,
                "Bearer " + first["token"],
                "127.0.0.1",
            )
            self.assertEqual(
                accounts.authenticate(
                    db, session, "Bearer " + second["token"], "127.0.0.1"
                )["id"],
                first["id"],
            )
