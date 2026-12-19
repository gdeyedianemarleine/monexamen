"""Production catalogue. A release decision applies to one immutable document."""
from datetime import date
import json
import os
import re
import time

from accounts import authenticate, AccountError
from approvals import digest


def visas():
    entries = json.loads(os.getenv("MISSION_VISAS", "{}"))
    if not isinstance(entries, dict):
        raise ValueError("Registre invalide.")
    for key, entry in entries.items():
        if (not re.fullmatch("[a-f0-9]{64}", key) or not isinstance(entry, dict)
                or set(entry) != {"visa", "date", "access"}
                or not isinstance(entry["visa"], str) or not entry["visa"].strip()
                or not isinstance(entry["date"], str)
                or date.fromisoformat(entry["date"]) > date.today()
                or entry["access"] not in ("free", "pass")):
            raise ValueError("Décision pédagogique invalide.")
    return entries


def released(rows, access):
    entries = visas()
    return [r for r in rows if entries.get(digest(r["content"]), {}).get("access") == access]


def premium(db, auth, rows):
    from billing import _init
    user = authenticate(db, {"action": "session"}, auth, "")["id"]
    _init(db)
    if not db.execute(
        "SELECT 1 FROM billing_orders WHERE learner=? AND status='ACCEPTED' AND expires>? LIMIT 1",
        (user, int(time.time())),
    ).fetchone():
        raise AccountError(403, "Pass actif requis.")
    return released(rows, "pass")
