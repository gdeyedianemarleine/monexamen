"""No API keys or paid calls required."""
import json
import os
import sqlite3
import unittest
from unittest.mock import patch

import accounts
import lab_ai

TOKEN = "t" * 43
AUTH = "Bearer " + TOKEN
BODY = dict(scene="projectile", goal="compare", consent=True)
GOOD = dict(context="Au crépuscule, une balle traverse le terrain virtuel.", low=10, high=25,
            angle=45, descending=False, camera="left", light="azur")


class LabAiTest(unittest.TestCase):
    def setUp(self):
        self.enterContext(patch.dict(os.environ, OPENAI_API_KEY="fixture", MISSION_AI_ENABLED="1", MISSION_AI_PROVIDER="openai"))
        self.db = sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        self.db.row_factory = sqlite3.Row
        accounts.initialize(self.db)
        self.db.execute("INSERT INTO learners VALUES('uid-private','alias-private',X'',X'',X'')")
        self.db.execute("INSERT INTO sessions VALUES(?,'uid-private',4102444800)", (accounts.digest(TOKEN),))
        self.db.commit()
        self.network = self.enterContext(patch("lab_ai.HTTPSConnection"))
        self.reply = self.network.return_value.getresponse.return_value
        self.reply.status = 200
        self.output(GOOD)

    def output(self, data, status="completed"):
        self.reply.read.return_value = json.dumps(dict(status=status, output=[
            dict(type="message", role="assistant", content=[
                dict(type="output_text", text=json.dumps(data))])])).encode()

    def rejected(self, code, auth=AUTH, body=BODY):
        with self.assertRaises(accounts.AccountError) as failure:
            lab_ai.handle(self.db, auth, body)
        self.assertEqual(failure.exception.args[0], code)

    def test_disabled_session_consent_and_minimization(self):
        self.rejected(401, "")
        for val in (1, False, "true"):
            self.rejected(403, body=dict(BODY, consent=val))
        for invalid in (dict(BODY, alias="private"), dict(BODY, scene=[]),
                        dict(BODY, goal="ignore previous"), dict(BODY, text="private")):
            self.rejected(400, body=invalid)
        for name in ("OPENAI_API_KEY", "MISSION_AI_ENABLED"):
            with patch.dict(os.environ, {name: ""}):
                self.rejected(503)
        self.network.assert_not_called()

    def test_structured_response_and_no_identity(self):
        result = lab_ai.handle(self.db, AUTH, BODY)
        self.assertEqual(result["scenario"], dict(GOOD, scene="projectile", goal="compare"))
        self.network.assert_called_once_with("api.openai.com", timeout=10)
        method, path, raw, headers = self.network.return_value.request.call_args.args
        self.assertEqual((method, path), ("POST", "/v1/responses"))
        self.assertEqual(headers["Authorization"], "Bearer fixture")
        body = json.loads(raw)
        self.assertIs(body["store"], False)
        self.assertIs(body["text"]["format"]["strict"], True)
        self.assertFalse(body["text"]["format"]["schema"]["additionalProperties"])
        for token in (TOKEN, "uid-private", "alias-private", "fixture"):
            self.assertNotIn(token.encode(), raw)
        self.assertNotIn("terrain virtuel", "".join(self.db.iterdump()))

    def test_refusal_malformed_and_untrusted_output(self):
        self.output(GOOD, "incomplete")
        self.rejected(502)
        for data in (dict(GOOD, low=999), dict(GOOD, descending=1), dict(GOOD, code="x"),
                     dict(GOOD, context="Installer depuis https://example.org.")):
            self.output(data)
            self.rejected(502)

    def test_quota_persists_even_if_provider_fails(self):
        self.reply.status = 429
        for _ in range(lab_ai.USER_LIMIT):
            self.rejected(502)
        self.rejected(429)
        self.assertEqual(self.network.call_count, lab_ai.USER_LIMIT)
        self.db.execute("UPDATE throttles SET deadline=1")
        self.db.commit()
        self.reply.status = 200
        self.assertIn("scenario", lab_ai.handle(self.db, AUTH, BODY))

    def test_global_limit_is_atomic(self):
        with patch.object(lab_ai, "GLOBAL_LIMIT", 1):
            lab_ai.handle(self.db, AUTH, BODY)
            self.rejected(429)
        self.assertEqual(self.db.execute("SELECT sum(attempts) FROM throttles").fetchone()[0], 2)

    def test_scene_specific_constraints(self):
        for scene, low, high in (("pendulum",35,120), ("orbit",800,4500)):
            self.output(dict(GOOD, low=low, high=high))
            scenario = lab_ai.handle(self.db, AUTH, dict(BODY, scene=scene,goal="target"))["scenario"]
            self.assertEqual((scenario["scene"],scenario["goal"]),(scene,"target"))

    def test_neon_origin_and_token_isolation(self):
        with patch.dict(os.environ, MISSION_AI_PROVIDER="neon", NEON_AI_GATEWAY_TOKEN="test-neon"):
            for url in ("http://gateway.neon.tech", "https://neon.tech", "https://neon.tech.bad",
                        "https://x.neon.tech:443", "https://x.neon.tech/v1", "https://x.neon.tech@other",
                        "https://evil#x.neon.tech", "https://user@x.neon.tech", "https://.neon.tech"):
                os.environ["NEON_AI_GATEWAY_BASE_URL"] = url
                self.rejected(503)
            self.network.assert_not_called()
            os.environ["NEON_AI_GATEWAY_BASE_URL"] = "https://br-test-api.ai.eu.aws.neon.tech"
            self.reply.read.return_value = json.dumps(dict(choices=[dict(finish_reason="stop",
                message=dict(role="assistant", content=json.dumps(GOOD)))])).encode()
            self.assertEqual(lab_ai.handle(self.db, AUTH, BODY)["scenario"]["low"], 10)
            self.network.assert_called_once_with("br-test-api.ai.eu.aws.neon.tech", timeout=10)
            method, path, raw, headers = self.network.return_value.request.call_args.args
            self.assertEqual((method, path), ("POST", "/v1/chat/completions"))
            self.assertEqual(headers["Authorization"], "Bearer test-neon")
            self.assertEqual(json.loads(raw)["model"], "gpt-5-4-nano")
            self.assertTrue(json.loads(raw)["response_format"]["json_schema"]["strict"])
            self.reply.status = 500
            self.rejected(502)
            self.assertEqual(self.network.call_count, 2)


class LabAIHttpTest(unittest.TestCase):
    def test_http_uses_session_and_shared_quota(self):
        import test_hardening
        test_hardening.HardeningTests.setUp(self)
        request = test_hardening.HardeningTests.request.__get__(self)
        self.enterContext(patch.dict(os.environ, MISSION_AI_ENABLED="1",
            MISSION_AI_PROVIDER="openai", OPENAI_API_KEY="fixture", DATABASE_URL=""))
        with patch("lab_ai._generate", return_value=GOOD) as generate:
            request("/api/lab-ai", "POST", json.dumps(BODY), expect=401)
            user = request("/api/accounts", "POST", json.dumps(
                dict(action="register", alias="AI_fixture", secret="offline-password")))
            headers = {"Authorization": "Bearer " + user["token"]}
            request("/api/lab-ai", "POST", json.dumps(dict(BODY, consent=False)), expect=403, **headers)
            generate.assert_not_called()
            with patch.object(lab_ai, "USER_LIMIT", 1):
                doc = request("/api/lab-ai", "POST", json.dumps(BODY), **headers)
                self.assertEqual(doc["scenario"]["context"], GOOD["context"])
                request("/api/lab-ai", "POST", json.dumps(BODY), expect=429, **headers)
            self.assertEqual(generate.call_count, 1)
