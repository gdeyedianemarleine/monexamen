"""GeniusPay V3, hosted checkout, REST API v2. Only the server-to-server check may grant a pass."""

import calendar
import hmac
import logging
import uuid
import json
import os
import re
import secrets
import time
from datetime import datetime, timezone
from http.client import HTTPSConnection, HTTPException
from urllib.parse import urlsplit

from accounts import AccountError, authenticate

PRICES = {"7 jours": 500, "30 jours": 1500, "12 mois": 10000}
SITE = "geniuspay-v2-live"
REFERENCE = re.compile(r"MB[0-9a-f]{24}")


def _https(url, checkout=False):
    if not isinstance(url, str) or not url.isascii() or re.search(r"[\\\x00-\x20\x7f]", url):
        return False
    try:
        parsed = urlsplit(url)
        return (
            parsed.scheme == "https" and parsed.hostname and parsed.username is None
            and parsed.port in (None, 443) and not parsed.fragment
            and (not checkout or (parsed.netloc == "pay.geniuspay.ci" and parsed.path.startswith("/")))
        )
    except ValueError:
        return False


def merchant_key():
    # Never silently shadow a rotated key with a stale deployment alias.
    keys = {os.getenv(name, "").strip() for name in
            ("GENIUSPAY_SECRET_KEY", "GENIUSPAY_API_SECRET")}
    keys.discard("")
    return keys.pop() if len(keys) == 1 else ""


def _config():
    key = merchant_key()
    secret, url = (os.getenv("GENIUSPAY_" + k, "").strip()
                        for k in ("WEBHOOK_SECRET", "RETURN_URL"))
    if (os.getenv("GENIUSPAY_ENABLED") == "1" and _https(url)
            and re.fullmatch(r"sk_live_[!-~]+", key) and re.fullmatch(r"whsec_[!-~]+", secret)):
        return dict(key=key, secret=secret, url=url)
    return None


def _request(config, ref, payload=None):
    # One fixed TLS origin, no redirects, no logging of provider responses or API keys.
    conn = HTTPSConnection("api.geniuspay.ci", timeout=8)
    try:
        create = payload is not None
        conn.request("POST" if create else "GET",
                     "/v2/payments/" + ("initiate" if create else ref),
                     json.dumps(payload).encode() if create else None,
                     {"Content-Type": "application/json", "Accept": "application/json",
                      "Authorization": "Bearer " + config["key"]})
        response = conn.getresponse()
        raw = response.read(65537)
        if response.status in (200, 201) and len(raw) <= 65536:
            parsed = json.loads(raw)
            if isinstance(parsed, dict):
                return parsed
    except (HTTPException, OSError, ValueError, RecursionError):
        pass
    finally:
        conn.close()
    raise AccountError(502, "Réponse GeniusPay indisponible. Réessayez.")


def _checked(data, ref, amount):
    payment_id = data.get("transaction_id")
    if (data.get("reference") != ref or data.get("currency") != "XOF"
            or data.get("environment", "live") != "live"
            or str(data.get("public_reference", "")).startswith("GPS-")
            or data.get("country_code", "CI") != "CI"
            or type(data.get("amount")) is not int or data["amount"] != amount
            or not isinstance(payment_id, str)
            or not re.fullmatch("[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}", payment_id)):
        raise AccountError(502, "Transaction GeniusPay incohérente.")
    return payment_id


def _init(db):
    db.execute("""CREATE TABLE IF NOT EXISTS genius_transactions(
        ref TEXT PRIMARY KEY, payment_id TEXT UNIQUE, attempt TEXT NOT NULL UNIQUE)""")
    db.execute("CREATE TABLE IF NOT EXISTS genius_deliveries(delivery TEXT PRIMARY KEY)")
    db.execute("""CREATE TABLE IF NOT EXISTS billing_orders(
        ref TEXT PRIMARY KEY, learner TEXT NOT NULL, site TEXT NOT NULL,
        plan TEXT NOT NULL, amount INTEGER NOT NULL, created INTEGER NOT NULL,
        url TEXT, status TEXT NOT NULL DEFAULT 'PENDING',
        expires INTEGER NOT NULL DEFAULT 0)""")
    db.execute("""CREATE INDEX IF NOT EXISTS billing_learner
        ON billing_orders(learner,created DESC)""")


def _status(db, learner, config):
    expires = db.execute(
        "SELECT COALESCE(MAX(expires),0) FROM billing_orders WHERE learner=? AND status='ACCEPTED'",
        (learner,),
    ).fetchone()[0]
    orders = db.execute(
        """SELECT ref,plan,amount,'XOF' AS currency,status,created,expires
           FROM billing_orders WHERE learner=? ORDER BY created DESC,rowid DESC LIMIT 50""",
        (learner,),
    )
    return dict(enabled=bool(config), active=expires > time.time(), expires=expires,
                orders=[dict(row) for row in orders])


def campaigns():
    """Public coupon campaigns. Only the server chooses the final price."""
    try:
        items = json.loads(os.getenv("MISSION_COUPONS", "{}"))
        if not isinstance(items, dict):
            return {}
        return {code: item for code, item in items.items()
                if re.fullmatch("[A-Z0-9-]{4,32}", code)
                and isinstance(item, dict) and set(item) == {"plan", "amount", "expires"}
                and isinstance(item["plan"], str) and item["plan"] in PRICES
                and type(item["amount"]) is int and 100 <= item["amount"] < PRICES[item["plan"]]
                and type(item["expires"]) is int and time.time() < item["expires"] <= 253402300799}
    except ValueError:
        return {}


def _create(db, learner, plan, config, coupon=None):
    if not isinstance(plan, str) or plan not in PRICES:
        raise AccountError(400, "Pass inconnu.")
    amount = PRICES[plan]
    if coupon is not None:
        item = campaigns().get(coupon) if isinstance(coupon,str) else None
        if not item or item["plan"] != plan:
            raise AccountError(422,"Coupon inconnu ou expiré.")
        amount = item["amount"]
    now = int(time.time())
    db.execute("BEGIN IMMEDIATE")
    prior = db.execute(
        """SELECT b.ref,b.url,b.created,g.attempt FROM billing_orders b
           JOIN genius_transactions g ON g.ref=b.ref
           WHERE b.learner=? AND b.site=? AND b.plan=? AND b.amount=?
           AND b.status='PENDING' AND b.created>? ORDER BY b.created DESC LIMIT 1""",
        (learner, SITE, plan, amount, now - 900),
    ).fetchone()
    if prior and prior["url"]:
        db.commit()
        return prior["ref"], prior["url"]
    if prior:
        # A lost or delayed response must not result in a second payment.
        ref, attempt = prior["ref"], prior["attempt"]
    else:
        ref, attempt = "MB" + secrets.token_hex(12), str(uuid.uuid4())
        db.execute(
            """INSERT INTO billing_orders(ref,learner,site,plan,amount,created)
               VALUES(?,?,?,?,?,?)""",
            (ref, learner, SITE, plan, amount, now),
        )
        db.execute("INSERT INTO genius_transactions(ref,attempt) VALUES(?,?)", (ref, attempt))
    db.commit()
    data = _request(config, ref, dict(
        reference=ref, idempotency_key=attempt, amount=amount, currency="XOF",
        country_code="CI", success_url=config["url"], cancel_url=config["url"],
        fee_bearer="merchant",
    ))
    payment_id = _checked(data, ref, amount)
    url = data.get("checkout_url")
    if data.get("status") != "pending_checkout" or not _https(url, checkout=True):
        raise AccountError(502, "Guichet GeniusPay indisponible.")
    db.execute("BEGIN IMMEDIATE")
    if not db.execute(
        """UPDATE genius_transactions SET payment_id=? WHERE ref=?
           AND (payment_id IS NULL OR payment_id=?)""", (payment_id, ref, payment_id)
    ).rowcount:
        raise AccountError(502, "Transaction GeniusPay incohérente.")
    if not db.execute(
        "UPDATE billing_orders SET url=? WHERE ref=? AND status='PENDING'", (url, ref)
    ).rowcount:
        raise AccountError(409, "Statut modifié. Actualisez les commandes.")
    db.commit()
    return ref, url


def _extend(start, plan):
    if plan != "12 mois":
        return start + (7 if plan == "7 jours" else 30) * 86400
    date = datetime.fromtimestamp(start, timezone.utc)
    day = min(date.day, calendar.monthrange(date.year + 1, date.month)[1])
    return int(date.replace(year=date.year + 1, day=day).timestamp())


def _verify(db, ref, config, learner=None):
    if not isinstance(ref, str) or not REFERENCE.fullmatch(ref):
        raise AccountError(400, "Référence invalide.")
    row = db.execute(
        """SELECT b.learner,b.status,b.amount,b.plan,g.payment_id FROM billing_orders b
           JOIN genius_transactions g ON g.ref=b.ref WHERE b.ref=? AND b.site=?""", (ref, SITE)
    ).fetchone()
    if not row or (learner is not None and row["learner"] != learner):
        raise AccountError(404, "Commande introuvable.")
    if row["status"] != "PENDING":
        return
    if not row["payment_id"]:
        raise AccountError(503, "Relancez la création du pass pour reprendre la commande.")
    data = _request(config, ref)
    if _checked(data, ref, row["amount"]) != row["payment_id"]:
        raise AccountError(502, "Identifiant de transaction GeniusPay incohérent.")
    raw_status = data.get("status")
    if raw_status in ("pending_checkout", "pending", "initiated", "awaiting_otp", "processing"):
        return
    if raw_status not in ("completed", "failed", "cancelled", "expired", "refunded"):
        raise AccountError(502, "Statut GeniusPay à vérifier.")
    status = "ACCEPTED" if raw_status == "completed" else "REFUSED"
    db.execute("BEGIN IMMEDIATE")
    expires = 0
    if status == "ACCEPTED":
        latest = db.execute(
            "SELECT COALESCE(MAX(expires),0) FROM billing_orders WHERE learner=?",
            (row["learner"],),
        ).fetchone()[0]
        expires = _extend(max(latest, int(time.time())), row["plan"])
    # Two simultaneous confirmations cannot grant two passes or undo a grant.
    db.execute(
        """UPDATE billing_orders SET expires=?,status=?,url=NULL
           WHERE ref=? AND status='PENDING'""", (expires, status, ref),
    )
    db.commit()


def handle(db, body, auth):
    learner = authenticate(db, {"action": "session"}, auth, "")["id"]
    _init(db)
    action = body.get("action") if isinstance(body, dict) else None
    fields = {"status": {"action"}, "verify": {"action", "ref"}, "create": {"action", "plan"}}
    if action == "coupon" and set(body)=={"action","code"}:
        item = campaigns().get(body["code"]) if isinstance(body["code"],str) else None
        if item is None:
            raise AccountError(422,"Coupon inconnu ou expiré.")
        return item
    if action == "create" and "coupon" in body:
        if not isinstance(body["coupon"],str):
            raise AccountError(422,"Coupon incorrect.")
        fields["create"].add("coupon")
    if not isinstance(action, str) or fields.get(action) != set(body):
        raise AccountError(400, "Requête de paiement invalide.")
    config = _config()
    if action == "status":
        return _status(db, learner, config)
    if not config:
        raise AccountError(503, "Paiement non configuré.")
    if action == "create":
        ref, url = _create(db, learner, body["plan"], config, body.get("coupon"))
        return dict(_status(db, learner, config), ref=ref, paymentUrl=url)
    _verify(db, body["ref"], config, learner)
    return _status(db, learner, config)


def _signature(raw, headers, secret):
    stamp = headers.get("X-GeniusPay-Timestamp", "")
    signature = headers.get("X-GeniusPay-Signature", "")
    match = re.fullmatch(r"t=([0-9]{10}), *v1=([0-9a-f]{64})", signature)
    if (not match or match[1] != stamp or abs(int(time.time()) - int(stamp)) > 300
            or not hmac.compare_digest(match[2], hmac.digest(
                secret.encode(), stamp.encode() + b"." + raw, "sha256").hex())):
        raise AccountError(401, "Signature GeniusPay invalide ou périmée.")


def notify(db, raw, headers):
    config = _config()
    if not config:
        raise AccountError(503, "Paiement non configuré.")
    raw = raw.encode("utf-8") if isinstance(raw, str) else raw
    _signature(raw, headers, config["secret"])
    delivery = headers.get("X-GeniusPay-Delivery", "")
    if not re.fullmatch("[A-Za-z0-9_-]{1,128}", delivery):
        raise AccountError(400, "Identifiant de notification invalide.")
    _init(db)
    if db.execute("SELECT 1 FROM genius_deliveries WHERE delivery=?", (delivery,)).fetchone():
        return {"ok": True}
    event = json.loads(raw)
    if not isinstance(event, dict) or event.get("environment", "live") != "live":
        raise AccountError(400, "Notification GeniusPay invalide.")
    ref = event.get("transaction_ref")
    try:
        if not isinstance(ref, str) or not REFERENCE.fullmatch(ref):
            raise AccountError(404, "Référence inconnue.")
        _verify(db, ref, config)
    except AccountError as error:
        if error.args[0] != 404:
            raise
        logging.info("Notification GeniusPay pour une commande inconnue.")
        return {"ok": True}
    db.execute("INSERT INTO genius_deliveries VALUES (?) ON CONFLICT(delivery) DO NOTHING",
               (delivery,))
    db.commit()
    return {"ok": True}


def merchant_status():
    """Read-only account check. Never expose account identifiers or gateway response bodies."""
    config = _config()
    state = {"connector": bool(config), "sales_switch": sales_enabled()}
    if not config:
        return state
    conn = HTTPSConnection("api.geniuspay.ci", timeout=7)
    try:
        conn.request("GET", "/v2/account", headers={
            "Authorization": "Bearer " + config["key"], "Accept": "application/json"})
        response = conn.getresponse()
        state["http"] = response.status
        if response.status == 200:
            data = json.loads(response.read(65536))
            app, merchant = data["app"], data["merchant"]
            state.update(live=app.get("environment") == "live",
                         app_active=app.get("status") == "ACTIVE",
                         merchant_active=merchant.get("status") == "ACTIVE",
                         webhook=app.get("webhook_url") ==
                         os.environ["MISSION_ORIGIN"] + "/api/billing/notify")
    except (HTTPException, OSError, ValueError, KeyError, TypeError, AttributeError, RecursionError):
        state["http"] = 502
    finally:
        conn.close()
    return state


def sales_enabled():
    return os.getenv("MISSION_PASS_SALES") == "1"
