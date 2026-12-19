"""Checkout contract tests on isolated SQLite, with no external request."""
import json
import os
import sqlite3
import unittest
from datetime import datetime, timezone
from unittest.mock import patch

import accounts
import billing

CONFIG = dict(CINETPAY_ENABLED="1", CINETPAY_SITE_ID="12345", CINETPAY_APIKEY="test-only",
              CINETPAY_NOTIFY_URL="https://school.invalid/api/billing/notify",
              CINETPAY_RETURN_URL="https://school.invalid/app/")
URL = "https://checkout.cinetpay.com/payment/example"
AUTH = "Bearer " + "a" * 43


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

    def reply(self, code="00", **data):
        wire = json.dumps(dict(code=code, data=data)).encode()
        self.conn.getresponse.return_value.read.return_value = wire

    def call(self, action="status", auth=AUTH, **kwargs):
        return billing.handle(self.db, dict(action=action, **kwargs), auth)

    def start(self, plan="7 jours"):
        self.reply("201", payment_url=URL)
        self.order = self.call("create", plan=plan)
        self.ref = self.order["ref"]
        self.form = dict(cpm_site_id="12345", cpm_trans_id=self.ref)
        self.data = dict(status="ACCEPTED", metadata=self.ref, amount="500", currency="XOF")
        return self.ref

    def payload(self, endpoint):
        method, path, data, _ = self.conn.request.call_args.args
        self.assertEqual((method, path), ("POST", endpoint))
        return json.loads(data)

    def test_disabled(self):
        del os.environ["CINETPAY_APIKEY"]
        self.assertEqual(self.call(), dict(enabled=False, active=False, orders=[], expires=0))
        with self.assertRaises(accounts.AccountError) as err:
            self.call("create", plan="7 jours")
        self.assertEqual(err.exception.args[0], 503)
        with self.assertRaises(accounts.AccountError):
            billing.notify(self.db, {})
        self.conn.request.assert_not_called()

    def test_owner_amount_and_retry(self):
        for request in (dict(auth=""), dict(plan=1), dict(plan="gratuit"),
                        dict(plan="7 jours", amount=1), dict(plan="7 jours", learner="b")):
            with self.assertRaises(accounts.AccountError):
                self.call("create", **request)
        ref = self.start()
        data = self.payload("/v2/payment")
        self.assertEqual((data["amount"], data["currency"], data["metadata"],
                          data["transaction_id"]), (500, "XOF", ref, ref))
        self.assertEqual(self.order["paymentUrl"], URL)
        self.assertEqual(self.call("create", plan="7 jours"), self.order)
        self.assertNotIn("paymentUrl", self.call())
        other = "Bearer " + "b" * 43
        self.assertEqual(self.call(auth=other)["orders"], [])
        with self.assertRaises(accounts.AccountError):
            self.call("verify", auth=other, ref=ref)
        self.assertEqual(self.conn.request.call_count, 1)

    def test_bad_initialization(self):
        for url in ["http://checkout.cinetpay.com/abc", "https://checkout.cinetpay.com.bad/abc",
                    "https://checkout.cinetpay.com@bad/abc", URL + "\n", None]:
            self.reply("201", payment_url=url)
            with self.assertRaises(accounts.AccountError):
                self.call("create", plan="30 jours")
        self.assertEqual(self.call()["orders"], [])
        self.conn.getresponse.side_effect = TimeoutError()
        with self.assertRaises(accounts.AccountError):
            self.call("create", plan="30 jours")
        self.assertEqual(self.call()["orders"], [])

    def test_fake_notice_never_enough(self):
        ref = self.start()
        for form in [{}, dict(self.form, cpm_site_id="13"), dict(self.form, cpm_trans_id="x")]:
            with self.assertRaises(accounts.AccountError):
                billing.notify(self.db, form)
        self.reply("623", status="WAITING_FOR_CUSTOMER")
        billing.notify(self.db, dict(self.form, cpm_result="00", status="ACCEPTED"))
        self.assertEqual(self.payload("/v2/payment/check"),
                         dict(apikey="test-only", site_id="12345", transaction_id=ref))
        self.assertFalse(self.call()["active"])
        for bad in (dict(amount="499"), dict(amount="500.01"), dict(status="UNKNOWN"),
                    dict(currency="XAF"), dict(site_id="2"), dict(metadata="wrong"),
                    dict(transaction_id="wrong"), dict(metadata=None), dict(code="201")):
            self.reply(**dict(self.data, **bad))
            with self.assertRaises(accounts.AccountError):
                billing.notify(self.db, self.form)
            self.assertFalse(self.call()["active"])
        self.reply("600", **dict(self.data, status="REFUSED"))
        self.assertEqual(self.call("verify", ref=ref)["orders"][0]["status"], "REFUSED")
        self.assertFalse(self.call()["active"])

    def test_grant_once_and_stack(self):
        ref = self.start()
        self.reply(**self.data)
        billing.notify(self.db, self.form)
        expiry = self.now() + 7 * 86400
        for _ in range(2):
            billing.notify(self.db, self.form)
            status = self.call("verify", ref=ref)
            self.assertEqual(status["expires"], expiry)
            self.assertTrue(status["active"])
        self.assertEqual(self.conn.request.call_count, 2)
        ref = self.start("30 jours")
        self.reply(status="ACCEPTED", amount="1500.00", currency="XOF", transaction_id=ref)
        expiry += 30 * 86400
        self.assertEqual(self.call("verify", ref=ref)["expires"], expiry)
        self.now.return_value = expiry
        self.assertFalse(self.call()["active"])

    def test_calendar_year(self):
        self.now.return_value = int(datetime(2024, 2, 29, tzinfo=timezone.utc).timestamp())
        ref = self.start("12 mois")
        self.reply(**dict(self.data, amount=10000))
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
            **CONFIG, "MISSION_LIVE": "1", "MISSION_VISAS": "{}", "DATABASE_URL": "",
            "CINETPAY_NOTIFY_URL": "https://school.test/api/billing/notify",
            "CINETPAY_RETURN_URL": "https://school.test/app/",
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

    @patch("billing._post")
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

    def test_webhook_and_direct_verification(self):
        from concurrent.futures import ThreadPoolExecutor
        from threading import Barrier
        from urllib.parse import urlencode

        self.approve("free", "pass")
        self.request("/api/premium", expect=401)
        self.request("/api/premium", expect=403, **self.auth)
        public = self.request("/api/lessons")["lessons"]
        self.assertEqual([row["id"] for row in public], ["free"])
        refs = []
        barrier = Barrier(2)

        def provider(path, payload):
            if path == "":
                refs.append(payload["transaction_id"])
                return dict(code="201", data=dict(payment_url=URL))
            barrier.wait(5)  # Both callers must read PENDING before either confirms.
            return dict(code="00", data=dict(amount=500, currency="XOF",
                                             status="ACCEPTED", metadata=refs[0]))

        with patch("billing._post", side_effect=provider):
            order = self.post("create", plan="7 jours")
            self.request("/api/premium", expect=403, **self.auth)
            form = urlencode(dict(cpm_site_id="12345", cpm_trans_id=order["ref"]))
            with ThreadPoolExecutor(2) as pool:
                verify = pool.submit(self.post, "verify", ref=order["ref"])
                ack = self.request("/api/billing/notify", "POST", form,
                                   **{"Content-Type": "application/x-www-form-urlencoded"})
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
