"""Two-client transport test for snapshot isolation, deletion and conflicts."""
import json
import unittest
from concurrent.futures import ThreadPoolExecutor
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import test_accounts


class ProgressTest(unittest.TestCase):
    setUp = test_accounts.AccountTest.setUp
    account = test_accounts.AccountTest.request

    def sync(self, token, body=None):
        req = Request(self.url.replace("accounts", "progress"),
                      None if body is None else json.dumps(body).encode(),
                      {"Authorization": "Bearer " + token, "Content-Type": "application/json"},
                      method="GET" if body is None else "PUT")
        try:
            result = urlopen(req, timeout=8)
        except HTTPError as exc:
            result = exc
        with result:
            return result.status, json.load(result)

    def test_private_snapshot(self):
        owner = self.account("register")["token"]
        other = self.account("register", alias="Autre_1")["token"]
        second = self.account("login")["token"]
        empty = dict(version=0, data={})
        code = json.dumps(["BEPC", "Mathématiques", "Proportions", 1])
        data = dict(schema=1, diagnostic=[0, 1], quizzes={code: [2]}, results=[],
                    attempts=[], exams=[], pages={"page:" + code: "quiz"})
        req = dict(version=0, data=data)
        self.assertEqual(self.sync("", req)[0], 401)
        self.assertEqual(self.sync(owner), (200, empty))
        for extra in ({"token": "abc"}, {"pages": {"alias": "profil"}},
                      {"exams": [False]}, {"quizzes": {"a": [True]}}):
            bad = dict(version=0, data={**data, **extra})
            self.assertEqual(self.sync(owner, bad)[0], 422)
        with ThreadPoolExecutor(2) as pool:
            replies = list(pool.map(lambda t: self.sync(t, req), [owner, second]))
        self.assertEqual(sorted(r[0] for r in replies), [200, 409])
        self.assertEqual(self.sync(other), (200, empty))
        self.assertEqual(self.sync(second), (200, dict(version=1, data=data)))
        self.assertEqual(self.sync(second, dict(version=1, data={})),
                         (200, dict(version=2, data={})))
        self.assertEqual(self.sync(owner, req)[0], 409)
        self.assertEqual(self.sync(owner), (200, dict(version=2, data={})))
        self.account("logout", token=owner)
        self.assertEqual(self.sync(owner)[0], 401)
