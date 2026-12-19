"""Production catalogue. A release decision applies to one immutable document."""
from datetime import date
import json
import hashlib
from functools import lru_cache
from pathlib import Path
import os
import re
import time

from accounts import authenticate, AccountError
from approvals import digest


SERIES = frozenset("A A1 A2 B C D E F F1 F2 F3 F4 G1 G2 GC2".split())


def valid_scope(entry):
    if "series" not in entry:
        return True
    scope = entry["series"]
    return (isinstance(scope, list) and 0 < len(scope) <= len(SERIES)
            and all(isinstance(item, str) and item in SERIES for item in scope)
            and len(set(scope)) == len(scope))


def visas():
    entries = json.loads(os.getenv("MISSION_VISAS", "{}"))
    if not isinstance(entries, dict):
        raise ValueError("Registre invalide.")
    for key, entry in entries.items():
        if (not re.fullmatch("[a-f0-9]{64}", key) or not isinstance(entry, dict)
                or set(entry) - {"series"} != {"visa", "date", "access"}
                or not valid_scope(entry)
                or not isinstance(entry["visa"], str) or not entry["visa"].strip()
                or not isinstance(entry["date"], str)
                or date.fromisoformat(entry["date"]) > date.today()
                or entry["access"] not in ("free", "pass")):
            raise ValueError("Décision pédagogique invalide.")
    return entries


@lru_cache(maxsize=1)
def review_manifest(expected):
    """Opt in to an exact release of free MISSION revision exercises."""
    if not expected:
        return {}
    raw = (Path(__file__).resolve().parent / "content/release.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError("Registre de révision incompatible.")
    return json.loads(raw)


@lru_cache(maxsize=1)
def technical_manifest(expected):
    if not expected:
        return {}
    raw = Path(__file__).with_name("content").joinpath("technical.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError("Registre technique incompatible.")
    return json.loads(raw)


@lru_cache(maxsize=1)
def extension_manifest(expected):
    if not expected:
        return {}
    raw = Path(__file__).with_name("content").joinpath("extension.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError("Registre complémentaire incompatible.")
    return json.loads(raw)


FILMS = {
    "Dérivée et tangente": "tangente",
    "Projectile et énergie mécanique": "tir",
    "Révision · Calculer une variation en pourcentage": "proportion",
}


def released(rows, access):
    entries = visas()
    revisions = review_manifest(os.getenv("MISSION_REVIEW_SHA256"))
    technical = technical_manifest(os.getenv("MISSION_TECH_SHA256"))
    extension = extension_manifest(os.getenv("MISSION_EXTENSION_SHA256"))
    selected = []
    for row in rows:
        key = digest(row["content"])
        if key in entries:
            if entries[key]["access"] == access:
                result = dict(row)
                if key in revisions:
                    result.update(ref=revisions[key]["ref"], order=revisions[key]["number"])
                if "series" in entries[key]:
                    result["series"] = entries[key]["series"]
                selected.append(result)
        elif access == "free" and key in extension:
            meta = extension[key]
            item = {**row, "ref": meta["ref"], "order": meta["number"]}
            if "series" in meta:
                item["series"] = meta["series"]
            selected.append(item)
        elif access == "free" and key in technical:
            meta = technical[key]
            selected.append({**row, "ref": meta["ref"], "series": meta["series"], "order": meta["number"]})
        elif access == "free" and key in revisions:
            meta = revisions[key]
            selected.append({**row, "ref": meta["ref"], "order": meta["number"]})
    for row in selected:
        film = FILMS.get(row["content"].get("title"))
        if film and digest(row["content"]) in revisions:
            row["video"] = f"https://monexamen.vercel.app/media/{film}.mp4"
    return sorted(selected, key=lambda r: r.get("order", 0))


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


def review_papers():
    """Study proposals for educators only. No editorial decision is implied."""
    from base64 import b64encode
    from pathlib import Path
    root = Path(__file__).resolve().parent
    rows = json.loads((root / 'content/dpfc/propositions.json').read_text())
    for row in rows:
        if 'figure' in row:
            if not re.fullmatch(r'bac-[0-9]+\.png', row['figure']):
                raise ValueError("Figure inconnue.")
            data = (root / 'mobile/assets/figures' / row['figure']).read_bytes()
            row['image'] = b64encode(data).decode('ascii')
    return rows
