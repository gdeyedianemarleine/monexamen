"""CinetPay Checkout v2. Only the server-to-server check may grant a pass."""

import calendar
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
HOST = "checkout.cinetpay.com"
REFERENCE = re.compile(r"MB[0-9a-f]{24}")


def _https(url, checkout=False):
    if not isinstance(url, str) or not url.isascii() or re.search(r"[\\\x00-\x20\x7f]", url):
        return False
    try:
        parsed = urlsplit(url)
        return (
            parsed.scheme == "https" and parsed.hostname and parsed.username is None
            and parsed.port in (None, 443) and not parsed.fragment
            and (not checkout or (parsed.netloc == HOST and parsed.path.startswith("/")))
        )
    except ValueError:
        return False


def _config():
    key, site, notify_url, return_url = (
        os.getenv("CINETPAY_" + k, "").strip()
        for k in ("APIKEY", "SITE_ID", "NOTIFY_URL", "RETURN_URL")
    )
    if (os.getenv("CINETPAY_ENABLED") == "1" and key and re.fullmatch("[0-9]+", site)
            and _https(notify_url) and _https(return_url)
            and urlsplit(notify_url).path == "/api/billing/notify"
            and not urlsplit(notify_url).query):
        return dict(apikey=key, site_id=site, notify_url=notify_url, return_url=return_url)
    return None


def _post(path, payload):
    # One fixed TLS origin, no redirects, no logging of provider responses or API keys.
    conn = HTTPSConnection(HOST, timeout=8)
    try:
        conn.request("POST", "/v2/payment" + path, json.dumps(payload).encode(),
                     {"Content-Type": "application/json", "Accept": "application/json"})
        response = conn.getresponse()
        raw = response.read(65537)
        if response.status == 200 and len(raw) <= 65536:
            parsed = json.loads(raw)
            if isinstance(parsed, dict) and isinstance(parsed.get("data"), dict):
                return parsed
    except (HTTPException, OSError, ValueError, RecursionError):
        pass
    finally:
        conn.close()
    raise AccountError(502, "Réponse du prestataire indisponible. Réessayez.")


def _init(db):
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


def _create(db, learner, plan, config):
    if not isinstance(plan, str) or plan not in PRICES:
        raise AccountError(400, "Pass inconnu.")
    site = config["site_id"]
    now = int(time.time())
    db.execute("BEGIN IMMEDIATE")
    prior = db.execute(
        """SELECT ref,url,created FROM billing_orders WHERE learner=? AND site=?
           AND plan=? AND amount=? AND status='PENDING' AND created>?
           ORDER BY created DESC LIMIT 1""",
        (learner, site, plan, PRICES[plan], now - 900),
    ).fetchone()
    if prior and prior["url"]:
        db.commit()
        return prior["ref"], prior["url"]
    if prior and prior["created"] > now - 30:
        db.rollback()
        raise AccountError(409, "Création en cours. Veuillez patienter.")
    ref = "MB" + secrets.token_hex(12)
    db.execute(
        """INSERT INTO billing_orders(ref,learner,site,plan,amount,created)
           VALUES(?,?,?,?,?,?)""",
        (ref, learner, site, plan, PRICES[plan], now),
    )
    db.commit()  # Never hold the SQLite write lock during a network call.
    try:
        result = _post("", dict(
            **config, transaction_id=ref, metadata=ref, amount=PRICES[plan],
            currency="XOF", description="Mission BEPC BAC Pass " + plan,
            channels="MOBILE_MONEY", lang="fr",
        ))
        url = result["data"].get("payment_url")
        if str(result.get("code")) != "201" or not _https(url, checkout=True):
            raise AccountError(502, "Initialisation du paiement impossible.")
    except AccountError:
        db.execute("DELETE FROM billing_orders WHERE ref=? AND status='PENDING'", (ref,))
        db.commit()
        raise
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
        "SELECT * FROM billing_orders WHERE ref=? AND site=?", (ref, config["site_id"])
    ).fetchone()
    if not row or (learner is not None and row["learner"] != learner):
        raise AccountError(404, "Commande introuvable.")
    if row["status"] == "ACCEPTED":
        return
    result = _post("/check", dict(apikey=config["apikey"], site_id=row["site"],
                                  transaction_id=ref))
    data = result["data"]
    status = data.get("status")
    if status in ("PENDING", "WAITING_FOR_CUSTOMER", "WAITING_CUSTOMER_TO_VALIDATE",
                  "WAITING_FOR_CUSTOMER_TO_VALIDATE"):
        return
    # Checkout v2 may echo only metadata, which we set to the unique order ref.
    if (data.get("transaction_id", data.get("metadata")) != ref
            or data.get("metadata", ref) != ref
            or str(data.get("site_id", row["site"])) != row["site"]
            or data.get("currency") != "XOF"
            or not re.fullmatch(str(row["amount"]) + r"(?:\.0{1,2})?", str(data.get("amount")))
            or (str(result.get("code")), status) not in (("00", "ACCEPTED"), ("600", "REFUSED"))):
        raise AccountError(502, "Le prestataire n’a pas confirmé les données de cette commande.")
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
           WHERE ref=? AND status!='ACCEPTED'""", (expires, status, ref),
    )
    db.commit()


def handle(db, body, auth):
    learner = authenticate(db, {"action": "session"}, auth, "")["id"]
    _init(db)
    action = body.get("action") if isinstance(body, dict) else None
    fields = {"status": {"action"}, "verify": {"action", "ref"}, "create": {"action", "plan"}}
    if not isinstance(action, str) or fields.get(action) != set(body):
        raise AccountError(400, "Requête de paiement invalide.")
    config = _config()
    if action == "status":
        return _status(db, learner, config)
    if not config:
        raise AccountError(503, "Paiement non configuré.")
    if action == "create":
        ref, url = _create(db, learner, body["plan"], config)
        return dict(_status(db, learner, config), ref=ref, paymentUrl=url)
    _verify(db, body["ref"], config, learner)
    return _status(db, learner, config)


def notify(db, form):
    config = _config()
    if not config:
        raise AccountError(503, "Paiement non configuré.")
    if form.get("cpm_site_id") != config["site_id"]:
        raise AccountError(400, "Site marchand invalide.")
    _init(db)
    _verify(db, form.get("cpm_trans_id"), config)
    return {"ok": True}
