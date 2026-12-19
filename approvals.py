"""Policy for public lessons in controlled mode. Authorizations live outside Git."""
import csv
from datetime import date
import hashlib
import json
import os
from pathlib import Path
import sys

COLUMNS = ["sha256", "discipline", "niveau", "titre", "decision", "visa", "date"]


def digest(doc):
    canonical = json.dumps(doc, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode()).hexdigest()


def template(docs, output):
    writer = csv.writer(output)
    writer.writerow(COLUMNS)
    for doc in docs:
        writer.writerow([digest(doc), doc["subject"], doc["level"], doc["title"],
                         "A_RELIRE", "", ""])


def allowed(path):
    if not path:
        return set()
    seen, approved = set(), set()
    with Path(path).open(encoding="utf-8-sig", newline="") as src:
        rows = csv.DictReader(src)
        if rows.fieldnames != COLUMNS:
            raise ValueError("Registre non reconnu")
        for row in rows:
            key = row["sha256"]
            if not key or key in seen or None in row or None in row.values():
                raise ValueError("Ligne invalide ou dupliquée")
            seen.add(key)
            if row["decision"] in ("A_RELIRE", "REFUSE"):
                continue
            if (row["decision"] != "APPROUVE" or not row["visa"].strip()
                    or date.fromisoformat(row["date"]) > date.today()):
                raise ValueError("Visa incomplet")
            approved.add(key)
    return approved


def visible(rows):
    try:
        approved = allowed(os.getenv("MISSION_APPROVALS"))
    except (OSError, ValueError, csv.Error):
        raise OSError("Registre indisponible") from None
    return [r for r in rows if digest(r["content"]) in approved]


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--published", action="store_true")
    if parser.parse_args().published:
        import sqlite3
        from contextlib import closing
        from server import catalog
        path = Path(os.environ["MISSION_DB"]).resolve()
        with closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True)) as db:
            db.row_factory = sqlite3.Row
            docs = {digest(r["content"]): r["content"] for r in catalog(db, None)}
            template(docs.values(), sys.stdout)
    else:
        template(json.loads(Path("mobile/assets/lessons.json").read_text()), sys.stdout)
