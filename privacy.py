"""Permanent deletion by the account owner. Financial records are separate."""
import hmac
import accounts
from accounts import AccountError, authenticate


def erase(db, auth, body):
    if set(body) != {"action", "secret"} or not isinstance(body["secret"], str) or not 10 <= len(body["secret"]) <= 128:
        raise AccountError(400, "Mot de passe requis.")
    uid = authenticate(db, {"action": "session"}, auth, "")["id"]
    row = db.execute("SELECT salt,password_hash FROM learners WHERE id=?", (uid,)).fetchone()
    if not row or not accounts.SLOTS.acquire(blocking=False):
        raise AccountError(503, "Réessayez plus tard.")
    try:
        if not hmac.compare_digest(accounts.derive(body["secret"], row[0]), row[1]):
            raise AccountError(403, "Mot de passe incorrect.")
    finally:
        accounts.SLOTS.release()
    db.execute("BEGIN IMMEDIATE")
    if authenticate(db, {"action": "session"}, auth, "")["id"] != uid:
        raise AccountError(401, "Session expirée.")
    import support_api
    import community_api
    import study_api
    support_api._initialize(db)
    community_api.erase(db, uid)
    study_api.erase(db, uid)
    db.execute("DELETE FROM throttles WHERE bucket=?", (accounts.digest("lab-ai/user/" + uid),))
    db.execute("""CREATE TABLE IF NOT EXISTS progress(
        learner TEXT PRIMARY KEY, version INTEGER NOT NULL, data TEXT NOT NULL)""")
    db.execute("DELETE FROM progress WHERE learner=?", (uid,))
    db.execute("DELETE FROM support_tickets WHERE learner=?", (uid,))
    db.execute("DELETE FROM sessions WHERE learner=?", (uid,))
    if db.execute("DELETE FROM learners WHERE id=? AND password_hash=?", (uid, row[1])).rowcount != 1:
        raise AccountError(409, "Compte modifié.")
    return {"erased": True}
