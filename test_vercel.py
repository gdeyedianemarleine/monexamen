import json
import os
import secrets
import threading
import unittest
from contextlib import closing
from http.client import HTTPConnection
from unittest.mock import patch

from api.mission import configured, handler, route
import server


class VercelTests(unittest.TestCase):
    def setUp(self):
        self.env = dict(MISSION_MODE="controlled", MISSION_LIVE="1",
                        MISSION_ORIGIN="https://school.test", MISSION_AUTHOR=secrets.token_hex(24),
                        MISSION_REVIEWER=secrets.token_hex(24), VERCEL_ENV="production",
                        DATABASE_URL="postgresql://storage.test/app?sslmode=require")
        self.enterContext(patch.dict(os.environ, self.env, clear=True))

    def test_fail_closed(self):
        self.assertTrue(configured())
        for key, value in [("DATABASE_URL", ""), ("DATABASE_URL", "postgresql://db.test/app"),
                           ("MISSION_ORIGIN", "http://school.test"), ("MISSION_MODE", "local"),
                           ("MISSION_LIVE", "0"), ("MISSION_VISAS", '{"invalid": 1}'),
                           ("GENIUSPAY_ENABLED", "1"), ("MISSION_AUTHOR", "")]:
            with self.subTest(key=key), patch.dict(os.environ, {key: value}):
                self.assertFalse(configured())

    def test_rewrites(self):
        self.assertEqual(route("/api/billing/notify"), "/api/billing/notify")
        self.assertEqual(route("/api/mission?endpoint=billing%2Fnotify"), "/api/billing/notify")
        self.assertEqual(route("/api/mission?endpoint=healthz"), "/healthz")
        for path in ["/api/sources", "/api/mission?endpoint=sources", "/api/mission?endpoint=lessons&endpoint=accounts",
                     "/api/mission?endpoint=../web/catalog.json", "/api/mission"]:
            self.assertIsNone(route(path))

    def test_review_pack_is_private(self):
        from live_catalog import review_papers
        docs = review_papers()
        self.assertEqual(len(docs), 28)
        self.assertEqual(sum(len(x["papers"]) for x in docs), 57)
        self.assertEqual(sum("image" in x for x in docs), 12)
        self.assertLess(len(json.dumps(docs)), 4_000_000)

    def test_origin_and_proxy(self):
        service = server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
        threading.Thread(target=service.serve_forever, kwargs={"poll_interval":0.02}, daemon=True).start()
        self.addCleanup(service.server_close)
        self.addCleanup(service.shutdown)
        def call(path, host="school.test"):
            with closing(HTTPConnection("127.0.0.1", service.server_port, timeout=3)) as client:
                client.request("GET", path, headers={"Host":host, "X-Forwarded-Proto":"https",
                               "X-Vercel-Forwarded-For":"192.0.2.10","X-Real-IP":"bad"})
                response = client.getresponse()
                return response.status, json.load(response)
        self.assertEqual(call("/api/mission?endpoint=billing/notify"), (200, {"status":"ok"}))
        self.assertEqual(call("/api/mission?endpoint=lessons", "other.test")[0],403)
        self.assertEqual(call("/api/mission?endpoint=sources")[0],404)
        self.assertEqual(call("/api/mission?endpoint=corrections")[0],401)
        with patch.dict(os.environ, {"DATABASE_URL":""}):
            self.assertEqual(call("/api/mission?endpoint=healthz")[0],503)
