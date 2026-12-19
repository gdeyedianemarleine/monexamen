from accounts import authenticate, AccountError
import mimetypes
from urllib.parse import urlsplit, unquote
import hmac
import json
import os
import re
import sqlite3
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

WEB = Path(__file__).parent / "web"
CAT = json.loads((WEB / "catalog.json").read_text())
DB = os.getenv("MISSION_DB", "mission.sqlite")
ROLES = ("author", "reviewer")


def check(condition, message, status=422):
    if not condition:
        raise Problem(status, message)


class Problem(Exception):
    pass


def fields(obj, names):
    check(
        isinstance(obj, dict) and set(obj) == set(names.split()),
        "Champs manquants ou inconnus.",
    )


def string(value, limit=4000, required=True):
    check(
        isinstance(value, str)
        and len(value) <= limit
        and (not required or value.strip()),
        f"Texte requis ou trop long (maximum {limit} caractères).",
    )
    try:
        value.encode()
    except UnicodeError:
        raise Problem(422, "Unicode invalide.")


def validate(doc, strict=True):
    fields(doc, "schema title level subject skill source blocks")
    check(
        type(doc["schema"]) is int and doc["schema"] == 1,
        "Schéma de cours incompatible.",
    )
    check(
        doc["subject"] in CAT["subjects"] and doc["level"] in ["BEPC", "BAC"],
        "Discipline ou examen inconnu.",
    )
    for key in ["title", "skill", "source"]:
        string(doc[key], 200, strict)
    blocks = doc["blocks"]
    check(
        isinstance(blocks, list) and int(strict) <= len(blocks) <= 100,
        "Prévoir 1 à 100 blocs.",
    )
    seen = set()
    for pos, b in enumerate(blocks, 1):
        fields(b, "id type schema data settings alt")
        key, kind, data, settings = (b[k] for k in ("id", "type", "data", "settings"))
        check(
            isinstance(key, str)
            and re.fullmatch("[a-zA-Z0-9_-]{1,64}", key)
            and key not in seen,
            "Identifiant de bloc invalide ou en double.",
        )
        seen.add(key)
        check(
            type(b["schema"]) is int
            and b["schema"] == 1
            and isinstance(kind, str)
            and kind in CAT["types"],
            f"Bloc {pos} incompatible.",
        )
        string(b["alt"], 500, False)
        quiz = kind in ["choice", "boolean", "gap"]
        options = kind in ["choice", "boolean"]
        fields(
            settings,
            (
                "points"
                if quiz
                else "factor" if kind == "scale" else "model" if kind == "lab" else ""
            ),
        )
        fields(
            data,
            "text"
            + (" answer feedback" if quiz else " answer" if kind == "card" else "")
            + (" options" if options else ""),
        )
        string(data["text"], required=strict)
        if quiz:
            string(data["feedback"], required=strict)
            check(
                type(settings["points"]) is int and 1 <= settings["points"] <= 100,
                "Barème de 1 à 100.",
            )
        if options:
            vals = data["options"]
            check(
                isinstance(vals, list) and 2 <= len(vals) <= 6, "Prévoir 2 à 6 choix."
            )
            for val in vals:
                string(val, 300, strict)
            check(
                not strict or len({v.strip().lower() for v in vals}) == len(vals),
                "Choix identiques.",
            )
            check(
                kind != "boolean" or vals == ["Vrai", "Faux"],
                "Choix booléens invalides.",
            )
            check(
                type(data["answer"]) is int and 0 <= data["answer"] < len(vals),
                "Choisir une seule réponse.",
            )
        elif kind in ["card", "gap"]:
            string(data["answer"], required=strict)
        elif kind == "lab":
            check(
                settings["model"]
                in ("ohm", "projectile", "derivative", "lens", "foodweb"),
                "Simulation inconnue.",
            )
        elif kind == "scale":
            check(
                type(settings["factor"]) is int and 1 <= settings["factor"] <= 1000,
                "Coefficient de 1 à 1000.",
            )
    if strict:
        kinds = {b["type"] for b in blocks}
        check(
            {"objective", "situation"} <= kinds
            and kinds & {"choice", "boolean", "gap"},
            "Ajouter un objectif, une situation et un quiz.",
        )


def connect():
    db = sqlite3.connect(DB)
    db.row_factory = sqlite3.Row
    db.execute("""CREATE TABLE IF NOT EXISTS versions (
      id TEXT, version INTEGER, revision INTEGER, state TEXT, content TEXT, note TEXT,
      PRIMARY KEY(id, version))""")
    return db


def record(row):
    return {**dict(row), "content": json.loads(row["content"])}


def catalog(db, role):
    if role:
        return [
            record(r) for r in db.execute("SELECT * FROM versions ORDER BY rowid DESC")
        ]
    return [
        dict(id=r["id"], version=r["version"], content=json.loads(r["content"]))
        for r in db.execute("""SELECT * FROM versions v WHERE state='published'
            AND version=(SELECT max(version) FROM versions WHERE id=v.id AND state='published')
            ORDER BY rowid DESC""")
    ]


def change(db, role, req):
    fields(req, "action id revision content note")
    action, uid, rev = req["action"], req["id"], req["revision"]
    check(action in ["save", "submit", "publish", "return"], "Action inconnue.")
    review = action in ["publish", "return"]
    check(role == ("reviewer" if review else "author"), "Accès refusé.", 403)
    check(isinstance(uid, str) and type(rev) is int, "Référence invalide.")
    db.execute("BEGIN IMMEDIATE")
    old = db.execute(
        "SELECT * FROM versions WHERE id=? ORDER BY version DESC LIMIT 1", (uid,)
    ).fetchone()
    check(
        (not uid and rev == 0) or (old and old["revision"] == rev),
        "Version modifiée. Rechargez la liste.",
        409,
    )
    state = old["state"] if old else None
    check(review == (state == "pending"), "Transition impossible.", 409)
    doc = json.loads(old["content"]) if review else req["content"]
    validate(doc, action != "save")
    note = req["note"] if review else ""
    string(note, 500, action == "return")
    target = dict(
        save="draft", submit="pending", publish="published", **{"return": "draft"}
    )[action]
    version = old["version"] if old else 1
    uid = uid or uuid.uuid4().hex
    if state == "published":
        version += 1
    db.execute(
        "INSERT OR REPLACE INTO versions VALUES (?,?,?,?,?,?)",
        (uid, version, rev + 1, target, json.dumps(doc, ensure_ascii=False), note),
    )
    return record(
        db.execute(
            "SELECT * FROM versions WHERE id=? AND version=?", (uid, version)
        ).fetchone()
    )


class Handler(BaseHTTPRequestHandler):
    def respond(self, result, status=200, mime="application/json"):
        if not isinstance(result, bytes):
            result = json.dumps(result).encode()
        self.send_response(status)
        self.send_header(
            "Content-Type",
            mime
            + (
                "; charset=utf-8"
                if mime.startswith("text/") or mime == "application/json"
                else ""
            ),
        )
        self.send_header("Content-Length", str(len(result)))
        self.send_header("Cache-Control", "no-store")
        if self.path.startswith("/app/"):
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self' blob: data:; script-src 'self' blob: 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
            )
        else:
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
            )
        self.end_headers()
        self.wfile.write(result)

    def role(self):
        auth = self.headers.get("Authorization", "")
        if auth:
            for role in ROLES:
                key = os.getenv("MISSION_" + role.upper())
                if key and hmac.compare_digest(
                    auth.encode(), ("Bearer " + key).encode()
                ):
                    return role
            raise Problem(401, "Clé incorrecte.")

    def do_GET(self):
        try:
            if self.path == "/api/lessons":
                role = self.role()
                with connect() as db:
                    return self.respond(dict(role=role, lessons=catalog(db, role)))
            if self.path == "/samples.json":
                return self.respond(
                    (WEB.parent / "mobile/assets/lessons.json").read_bytes()
                )
            if self.path.startswith("/app/"):
                base = (WEB.parent / "mobile/build/web").resolve()
                relative = unquote(urlsplit(self.path).path[5:]) or "index.html"
                path = (base / relative).resolve()
                check(
                    path.is_relative_to(base)
                    and path.is_file()
                    and not path.name.endswith(".map"),
                    "Ressource absente",
                    404,
                )
                return self.respond(
                    path.read_bytes(),
                    mime=mimetypes.guess_type(path.name)[0]
                    or "application/octet-stream",
                )
            files = {
                "/lab.js": ("lab.js", "text/javascript"),
                "/lab.css": ("lab.css", "text/css"),
                "/": ("index.html", "text/html"),
                "/app.js": ("app.js", "text/javascript"),
                "/style.css": ("style.css", "text/css"),
                "/catalog.json": ("catalog.json", "application/json"),
                "/example.json": ("example.json", "application/json"),
                "/hill.svg": ("hill.svg", "image/svg+xml"),
            }
            check(self.path in files, "Introuvable", 404)
            name, mime = files[self.path]
            self.respond((WEB / name).read_bytes(), mime=mime)
        except (Problem, AccountError) as e:
            self.respond(e.args[1], e.args[0])

    def do_POST(self):
        try:
            if self.path == "/api/accounts":
                length = int(self.headers.get("Content-Length", 0))
                check(0 < length <= 4096, "Taille invalide.", 413)
                check(
                    self.headers.get_content_type() == "application/json",
                    "JSON attendu.",
                    415,
                )
                body = json.loads(self.rfile.read(length))
                with connect() as db:
                    response = authenticate(
                        db,
                        body,
                        self.headers.get("Authorization", ""),
                        self.client_address[0],
                    )
                return self.respond(response)
            check(self.path in ("/api/lessons", "/api/validate"), "Introuvable", 404)
            role = self.role()
            check(role or self.path == "/api/validate", "Clé requise.", 401)
            length = int(self.headers.get("Content-Length", 0))
            check(0 < length <= 1_000_000, "Taille invalide.", 413)
            req = json.loads(self.rfile.read(length))
            if self.path == "/api/validate":
                validate(req, False)
                return self.respond(True)
            with connect() as db:
                result = change(db, role, req)
            self.respond(result)
        except (Problem, AccountError) as e:
            self.respond(e.args[1], e.args[0])
        except (ValueError, RecursionError):
            self.respond("JSON invalide.", 400)


if __name__ == "__main__":
    a, b = [os.getenv("MISSION_" + r.upper()) for r in ROLES]
    if not a or not b or a == b:
        raise SystemExit(
            "Définir MISSION_AUTHOR et MISSION_REVIEWER avec deux clés distinctes."
        )
    ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
