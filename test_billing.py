"""Checkout contract tests on isolated SQLite, with no external request."""
import hmac
import time
import uuid
import json
import os
import sqlite3
import unittest
from datetime import datetime, timezone
from unittest.mock import patch

import accounts
import billing

CONFIG = dict(GENIUSPAY_ENABLED="1", GENIUSPAY_SECRET_KEY="sk_live_test_fixture_only",
              GENIUSPAY_WEBHOOK_SECRET="whsec_test_fixture_only",
              GENIUSPAY_RETURN_URL="https://school.invalid/app/")
URL = "https://pay.geniuspay.ci/order?token=example"
AUTH = "Bearer " + "a" * 43


def signed(raw, delivery="delivery-1", age=0):
    stamp = str(int(time.time()) - age)
    mac = hmac.digest(CONFIG["GENIUSPAY_WEBHOOK_SECRET"].encode(),
                      stamp.encode() + b"." + raw, "sha256").hex()
    return {"X-GeniusPay-Signature": f"t={stamp},v1={mac}",
            "X-GeniusPay-Timestamp": stamp, "X-GeniusPay-Delivery": delivery}


def receipt(ref, status="completed", amount=500):
    return dict(transaction_id=str(uuid.uuid5(uuid.NAMESPACE_URL, ref)), reference=ref,
                amount=amount, currency="XOF", status=status, checkout_url=URL)


class BillingTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        self.db.row_factory = sqlite3.Row
        self.addCleanup(self.db.close)
        accounts.initialize(self.db)
        for name in ("a", "b"):
            self.db.execute("INSERT INTO learners VALUES(?,?,X'00',X'00',X'00')", (name, name))
            self.db.execute("INSERT INTO sessions VALUES(?,?,?)",
                            (accounts.digest(name * 43), name, 4102444800))
        self.db.commit()
        self.enterContext(patch.dict(os.environ, CONFIG))
        self.now = self.enterContext(patch("time.time", return_value=1800000000))
        self.conn = self.enterContext(patch("billing.HTTPSConnection")).return_value
        self.conn.getresponse.return_value.status = 200

    def reply(self, **updates):
        def response(max_size):
            method, path, data, headers = self.conn.request.call_args.args
            self.assertEqual(headers["Authorization"], "Bearer " + CONFIG["GENIUSPAY_SECRET_KEY"])
            if method == "POST":
                self.assertEqual(path, "/v2/payments/initiate")
                payload = json.loads(data)
                info = receipt(payload["reference"], "pending_checkout", payload["amount"])
            else:
                self.assertIsNone(data)
                self.assertEqual(path, "/v2/payments/" + self.ref)
                info = receipt(self.ref)
            info.update(updates)
            return json.dumps(info).encode()
        self.conn.getresponse.return_value.read.side_effect = response

    def call(self, action="status", auth=AUTH, **kwargs):
        return billing.handle(self.db, dict(action=action, **kwargs), auth)

    def start(self, plan="7 jours"):
        self.reply()
        self.order = self.call("create", plan=plan)
        self.ref = self.order["ref"]
        self.body = json.dumps(dict(transaction_ref=self.ref, event_type="transaction.completed",
                                    new_status="completed")).encode()
        return self.ref

    def test_disabled(self):
        for key in CONFIG:
            with patch.dict(os.environ, {key: ""}):
                self.assertEqual(self.call(), dict(enabled=False, active=False, orders=[], expires=0))
                with self.assertRaises(accounts.AccountError) as err:
                    self.call("create", plan="7 jours")
                self.assertEqual(err.exception.args[0], 503)
                with self.assertRaises(accounts.AccountError):
                    billing.notify(self.db, b"", {})
        with patch.dict(os.environ, GENIUSPAY_SECRET_KEY="sk_sandbox_example"):
            self.assertFalse(self.call()["enabled"])
        self.conn.request.assert_not_called()

    def test_owner_amount_and_retry(self):
        for request in (dict(auth=""), dict(plan=1), dict(plan="gratuit"),
                        dict(plan="7 jours", amount=1), dict(plan="7 jours", learner="b")):
            with self.assertRaises(accounts.AccountError):
                self.call("create", **request)
        ref = self.start()
        data = json.loads(self.conn.request.call_args.args[2])
        self.assertEqual((data["amount"], data["currency"], data["country_code"],
                          data["reference"]), (500, "XOF", "CI", ref))
        self.assertEqual(uuid.UUID(data["idempotency_key"]).version, 4)
        self.assertEqual(self.order["paymentUrl"], URL)
        self.assertEqual(self.call("create", plan="7 jours"), self.order)
        self.assertNotIn("paymentUrl", self.call())
        other = "Bearer " + "b" * 43
        self.assertEqual(self.call(auth=other)["orders"], [])
        with self.assertRaises(accounts.AccountError):
            self.call("verify", auth=other, ref=ref)
        self.assertEqual(self.conn.request.call_count, 1)

    def test_bad_initialization_and_retry(self):
        for url in ["http://pay.geniuspay.ci/abc", "https://pay.geniuspay.ci.bad/abc",
                    "https://pay.geniuspay.ci@bad/abc", URL + "\n", None]:
            self.reply(checkout_url=url)
            with self.assertRaises(accounts.AccountError):
                self.call("create", plan="30 jours")
        self.conn.getresponse.side_effect = TimeoutError()
        with self.assertRaises(accounts.AccountError):
            self.call("create", plan="30 jours")
        self.conn.getresponse.side_effect = None
        self.start("30 jours")
        self.assertEqual(len(self.call()["orders"]), 1)
        self.assertEqual(len({c.args[2] for c in self.conn.request.call_args_list}), 1)

    def test_signature_and_replay(self):
        # Vector published at docs.geniuspay.ci/geniuspay-v3-guide-ia.md §7.
        raw = b'{"event_type":"transaction.completed","transaction_ref":"CMD-1","new_status":"completed","amount":5000,"currency":"XOF"}'
        self.now.return_value = 1764943200
        billing._signature(raw, {"X-GeniusPay-Timestamp": "1764943200",
            "X-GeniusPay-Signature": "t=1764943200,v1=b95bdc61fef3f3f415ae15674f452968613af5f794b51baa556c84bd7ba7ba7e"},
            "whsec_test_secret")
        self.start()
        for headers in [{}, signed(self.body, age=301), signed(self.body, age=-301),
                        signed(self.body + b" "), {**signed(self.body), "X-GeniusPay-Timestamp":"9"}]:
            with self.assertRaises(accounts.AccountError) as exc:
                billing.notify(self.db, self.body, headers)
            self.assertEqual(exc.exception.args[0], 401)
        self.assertEqual(self.conn.request.call_count, 1)
        self.reply(status="processing")
        billing.notify(self.db, self.body, signed(self.body))
        self.reply()
        billing.notify(self.db, self.body, signed(self.body))
        self.assertEqual(self.conn.request.call_count, 2)
        self.assertFalse(self.call()["active"])

    def test_fake_notice_never_enough(self):
        ref = self.start()
        for bad in (dict(amount=499), dict(amount=500.01), dict(status="UNKNOWN"),
                    dict(currency="XAF"), dict(reference="wrong"), dict(environment="sandbox"),
                    dict(transaction_id=str(uuid.uuid4())), dict(public_reference="GPS-demo")):
            self.reply(**bad)
            with self.assertRaises(accounts.AccountError):
                billing.notify(self.db, self.body, signed(self.body))
            self.assertFalse(self.call()["active"])
        self.reply(status="failed")
        self.assertEqual(self.call("verify", ref=ref)["orders"][0]["status"], "REFUSED")
        self.assertFalse(self.call()["active"])

    def test_grant_once_and_stack(self):
        ref = self.start()
        self.reply()
        billing.notify(self.db, self.body, signed(self.body))
        expiry = self.now() + 7 * 86400
        for _ in range(2):
            billing.notify(self.db, self.body, signed(self.body))
            status = self.call("verify", ref=ref)
            self.assertEqual(status["expires"], expiry)
            self.assertTrue(status["active"])
        self.assertEqual(self.conn.request.call_count, 2)
        ref = self.start("30 jours")
        self.reply(amount=1500)
        expiry += 30 * 86400
        self.assertEqual(self.call("verify", ref=ref)["expires"], expiry)
        self.now.return_value = expiry
        self.assertFalse(self.call()["active"])

    def test_calendar_year(self):
        self.now.return_value = int(datetime(2024, 2, 29, tzinfo=timezone.utc).timestamp())
        ref = self.start("12 mois")
        self.reply(amount=10000)
        expected = datetime(2025, 2, 28, tzinfo=timezone.utc).timestamp()
        self.assertEqual(self.call("verify", ref=ref)["expires"], expected)


class BillingHTTPTests(unittest.TestCase):
    def setUp(self):
        import server
        import test_hardening
        from contextlib import closing

        test_hardening.HardeningTests.setUp(self)
        self.request = test_hardening.HardeningTests.request.__get__(self)
        self.enterContext(patch.dict(os.environ, {
            **CONFIG, "MISSION_LIVE": "1", "MISSION_PASS_SALES": "1", "MISSION_VISAS": "{}", "DATABASE_URL": "",
            "GENIUSPAY_RETURN_URL": "https://school.test/app/",
        }))
        server.validate_config()
        self.db = self.enterContext(closing(server.connect()))
        user = self.request("/api/accounts", "POST", json.dumps(
            dict(action="register", alias="Eleve_1", secret="simulated-password")))
        self.auth = {"Authorization": "Bearer " + user["token"]}
        self.documents = {}
        for key in ("free", "pass", "unreviewed"):
            self.documents[key] = dict(title=key)
            self.db.execute("INSERT INTO versions VALUES (?,1,1,'published',?,'')",
                            (key, json.dumps(self.documents[key])))
        self.db.commit()

    def approve(self, *keys):
        from approvals import digest

        os.environ["MISSION_VISAS"] = json.dumps({
            digest(self.documents[key]): dict(visa="Fixture", date="2020-01-01", access=key)
            for key in keys
        })

    def post(self, action, expect=200, **fields):
        return self.request("/api/billing", "POST", json.dumps(dict(action=action, **fields)),
                            expect=expect, **self.auth)

    @patch("billing._request")
    def test_no_sales_without_exact_pass_approval(self, provider):
        self.approve("free")
        self.assertFalse(self.post("status")["enabled"])
        self.post("create", expect=503, plan="7 jours")
        self.approve("free", "pass")
        self.assertTrue(self.post("status")["enabled"])
        self.db.execute("INSERT INTO versions VALUES ('pass',2,1,'published',?,'')",
                        (json.dumps(dict(title="modified")),))
        self.db.commit()
        self.post("create", expect=503, plan="7 jours")
        self.assertFalse(self.post("status")["enabled"])
        provider.assert_not_called()

    @patch("billing._request")
    def test_connector_without_sales(self, gateway):
        self.approve("free", "pass")
        os.environ.pop("MISSION_PASS_SALES", None)
        self.assertFalse(self.post("status")["enabled"])
        self.post("create", expect=503, plan="7 jours")
        gateway.assert_not_called()

    @patch("billing.HTTPSConnection")
    def test_merchant_status(self, connection):
        import billing
        response = connection.return_value.getresponse.return_value
        response.status = 200
        response.read.return_value = json.dumps(dict(merchant=dict(status="ACTIVE", uuid="hidden"),
            app=dict(environment="live", status="ACTIVE", public_key="hidden",
                     webhook_url=os.environ["MISSION_ORIGIN"] + "/api/billing/notify"))).encode()
        self.assertEqual(billing.merchant_status(), dict(connector=True, sales_switch=True, http=200,
            merchant_active=True, app_active=True, live=True, webhook=True))
        connection.return_value.request.assert_called_once()
        self.assertEqual(connection.return_value.request.call_args.args, ("GET", "/v2/account"))
        response.status = 403
        self.assertEqual(billing.merchant_status(), dict(connector=True, sales_switch=True, http=403))

    @patch("billing.HTTPSConnection")
    def test_admin_distinguishes_gateway_authentication_from_access_denied(self, connection):
        # Production uses the API_SECRET spelling and checks the account before sales.
        token = "fixture-admin-merchant-read-only-" * 2
        secret = CONFIG["GENIUSPAY_SECRET_KEY"]
        with patch.dict(os.environ, MISSION_ADMIN=token, MISSION_PASS_SALES="0",
                        GENIUSPAY_SECRET_KEY="", GENIUSPAY_API_SECRET=secret):
            for status in (401, 403):
                with self.subTest(status=status):
                    connection.reset_mock()
                    gateway = connection.return_value
                    response = gateway.getresponse.return_value
                    response.status = status
                    result = self.request("/api/operations", "POST",
                                          json.dumps({"action": "merchantStatus"}),
                                          Authorization="Bearer " + token)
                    self.assertEqual(result, dict(connector=True, sales_switch=False,
                                                   http=status, pass_courses=0))
                    connection.assert_called_once()
                    self.assertEqual(connection.call_args.args, ("api.geniuspay.ci",))
                    gateway.request.assert_called_once_with("GET", "/v2/account", headers={
                        "Authorization": "Bearer " + secret, "Accept": "application/json"})
                    response.read.assert_not_called()
                    gateway.close.assert_called_once()

    def test_webhook_and_direct_verification(self):
        from concurrent.futures import ThreadPoolExecutor
        from threading import Barrier

        self.approve("free", "pass")
        self.request("/api/premium", expect=401)
        self.request("/api/premium", expect=403, **self.auth)
        public = self.request("/api/lessons")["lessons"]
        self.assertEqual([row["id"] for row in public], ["free"])
        barrier = Barrier(2)

        def provider(config, ref, payload=None):
            if payload:
                return receipt(ref, "pending_checkout")
            barrier.wait(5)
            return receipt(ref)

        with patch("billing._request", side_effect=provider):
            order = self.post("create", plan="7 jours")
            self.request("/api/premium", expect=403, **self.auth)
            raw = json.dumps(dict(transaction_ref=order["ref"], event_type="transaction.completed",
                                  new_status="completed")).encode()
            self.request("/api/billing/notify", "POST", raw, expect=401)
            with ThreadPoolExecutor(2) as pool:
                verify = pool.submit(self.post, "verify", ref=order["ref"])
                ack = self.request("/api/billing/notify", "POST", raw, **signed(raw))
                self.assertEqual(ack, {"ok": True})
                self.assertTrue(verify.result()["active"])
            confirmed = self.post("status")
            self.assertEqual(len(confirmed["orders"]), 1)
            self.assertAlmostEqual(confirmed["expires"] - order["orders"][0]["created"],
                                   7 * 86400, delta=15)
            premium = self.request("/api/premium", **self.auth)["lessons"]
            self.assertEqual([row["id"] for row in premium], ["pass"])
            self.approve("free")
            self.assertEqual(self.request("/api/premium", **self.auth)["lessons"], [])
            self.approve("free", "pass")
            self.db.execute("UPDATE billing_orders SET expires=1 WHERE ref=?", (order["ref"],))
            self.db.commit()
            self.assertFalse(self.post("status")["active"])
            self.request("/api/premium", expect=403, **self.auth)

class MerchantConfigTest(unittest.TestCase):
    def test_conflicting_secrets_disable_connector(self):
        with patch.dict(os.environ, CONFIG, clear=True):
            os.environ["GENIUSPAY_API_SECRET"] = "sk_live_other_fixture"
            self.assertIsNone(billing._config())
            os.environ["GENIUSPAY_SECRET_KEY"] = " "
            self.assertEqual(billing.merchant_key(), "sk_live_other_fixture")

    def test_vercel_merchant_alias(self):
        env = dict(CONFIG)
        env["GENIUSPAY_API_SECRET"] = env.pop("GENIUSPAY_SECRET_KEY")
        with patch.dict(os.environ, env, clear=True):
            self.assertEqual(billing._config()["key"], CONFIG["GENIUSPAY_SECRET_KEY"])
            os.environ["GENIUSPAY_ENABLED"] = "0"
            self.assertIsNone(billing._config())
