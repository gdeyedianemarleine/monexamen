"""Pseudonymous learner accounts. No credentials are returned on profile lookup."""

import hashlib
import hmac
import re
import secrets
import time
from threading import BoundedSemaphore

SLOTS = BoundedSemaphore(3)
TTL = 12 * 3600
MAX_SESSIONS = 5


class AccountError(Exception):
    pass


def digest(value):
    return hashlib.sha256(value.encode()).digest()


def derive(value, salt):
    return hashlib.scrypt(
        value.encode(), salt=salt, n=2**15, r=8, p=3, maxmem=64 * 1024 * 1024, dklen=32
    )


def initialize(db):
    db.execute("""CREATE TABLE IF NOT EXISTS learners(
        id TEXT PRIMARY KEY, alias TEXT COLLATE NOCASE UNIQUE, salt BLOB NOT NULL,
        password_hash BLOB NOT NULL, recovery_hash BLOB NOT NULL)""")
    db.execute("""CREATE TABLE IF NOT EXISTS sessions(
        hash BLOB PRIMARY KEY, learner TEXT NOT NULL, expires INTEGER NOT NULL)""")
    db.execute("CREATE INDEX IF NOT EXISTS sessions_learner ON sessions(learner)")
    db.execute("CREATE INDEX IF NOT EXISTS sessions_expiry ON sessions(expires)")
    db.execute("""CREATE TABLE IF NOT EXISTS throttles(
        bucket BLOB PRIMARY KEY, deadline INTEGER, attempts INTEGER)""")
    db.execute("CREATE INDEX IF NOT EXISTS throttles_deadline ON throttles(deadline)")


def authenticate(db, body, auth, address):
    if not isinstance(body, dict) or set(body) - {"action", "alias", "secret", "code"}:
        raise AccountError(400, "Requête invalide.")
    action = body.get("action")
    now = int(time.time())
    initialize(db)
    token = auth.removeprefix("Bearer ") if auth.startswith("Bearer ") else ""
    if action in ("logout", "session"):
        if not re.fullmatch(r"[A-Za-z0-9_-]{43}", token):
            raise AccountError(401, "Session absente ou invalide.")
        if action == "logout":
            db.execute("DELETE FROM sessions WHERE hash=?", (digest(token),))
            db.commit()
            return {}
        row = db.execute(
            """SELECT id,alias FROM learners JOIN sessions
            ON learners.id=sessions.learner WHERE hash=? AND expires>?""",
            (digest(token), now),
        ).fetchone()
        if not row:
            raise AccountError(401, "Session expirée. Reconnectez-vous.")
        return dict(row)
    if action not in ("register", "login", "recover"):
        raise AccountError(400, "Action inconnue.")
    alias, secret, code = (body.get(k, "") for k in ("alias", "secret", "code"))
    if not all(isinstance(v, str) for v in (alias, secret, code)):
        raise AccountError(400, "Champs invalides.")
    if len(code) > 128:
        raise AccountError(400, "Code trop long.")
    try:
        secret.encode()
        code.encode()
    except UnicodeError:
        raise AccountError(400, "Texte invalide.")
    alias = alias.strip()
    if not re.fullmatch("[a-zA-Z0-9_-]{3,32}", alias):
        raise AccountError(
            400, "Pseudo de 3 à 32 caractères (lettres, chiffres, tiret ou _)."
        )
    if not 10 <= len(secret) <= 128 or not secret.strip():
        raise AccountError(400, "Le mot de passe doit comporter 10 à 128 caractères.")
    # Reserve the address quota before creating per-user counters. This bounds
    # memory-hard work even when many different aliases are requested.
    bucket = digest("pair|" + address + "|" + alias.lower())
    alias_bucket = digest("name|" + alias.lower())
    limits = ((digest("ip|" + address), 60), (bucket, 8), (alias_bucket, 32))
    db.execute("BEGIN IMMEDIATE")
    db.execute("DELETE FROM throttles WHERE deadline<=?", (now,))
    db.execute("DELETE FROM sessions WHERE expires<=?", (now,))
    for key, limit in limits:
        db.execute(
            """INSERT INTO throttles VALUES (?,?,1) ON CONFLICT(bucket)
                   DO UPDATE SET attempts=attempts+1""",
            (key, now + 300),
        )
        attempts = db.execute(
            "SELECT attempts FROM throttles WHERE bucket=?", (key,)
        ).fetchone()[0]
        if attempts > limit:
            db.commit()
            raise AccountError(429, "Trop de tentatives. Réessayez dans cinq minutes.")
    db.commit()
    if not SLOTS.acquire(blocking=False):
        raise AccountError(503, "Serveur occupé, réessayez.")
    try:
        row = db.execute("SELECT * FROM learners WHERE alias=?", (alias,)).fetchone()
        salt = row["salt"] if row and action == "login" else secrets.token_bytes(16)
        password = derive(secret, salt)
        recovery = secrets.token_urlsafe(24)
        uid = row["id"] if row else secrets.token_hex(16)
        db.execute("BEGIN IMMEDIATE")
        if action == "register":
            if not db.execute(
                "INSERT OR IGNORE INTO learners VALUES (?,?,?,?,?)",
                (uid, alias, salt, password, digest(recovery)),
            ).rowcount:
                raise AccountError(409, "Pseudo indisponible.")
        elif action == "login":
            current = db.execute(
                "SELECT password_hash FROM learners WHERE id=?", (uid,)
            ).fetchone()
            if not current or not hmac.compare_digest(current[0], password):
                raise AccountError(401, "Pseudo ou mot de passe incorrect.")
        elif action == "recover":
            if not db.execute(
                """UPDATE learners SET salt=?, password_hash=?, recovery_hash=?
                WHERE id=? AND recovery_hash=?""",
                (salt, password, digest(recovery), uid, digest(code.strip())),
            ).rowcount:
                raise AccountError(
                    401, "Code de récupération incorrect ou déjà utilisé."
                )
            db.execute("DELETE FROM sessions WHERE learner=?", (uid,))
        session = secrets.token_urlsafe(32)
        db.execute(
            "INSERT INTO sessions VALUES (?,?,?)", (digest(session), uid, now + TTL)
        )
        db.execute(
            """DELETE FROM sessions WHERE learner=? AND rowid NOT IN (
            SELECT rowid FROM sessions WHERE learner=? ORDER BY rowid DESC LIMIT ?
            )""",
            (uid, uid, MAX_SESSIONS),
        )
        db.execute(
            "DELETE FROM throttles WHERE bucket IN (?,?)", (bucket, alias_bucket)
        )
        db.commit()
        result = dict(id=uid, alias=row["alias"] if row else alias, token=session)
        if action != "login":
            result["code"] = recovery
        return result
    except Exception:
        db.rollback()
        raise
    finally:
        SLOTS.release()
