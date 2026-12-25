import sys
import time
from contextlib import closing
from ipaddress import ip_address
from threading import BoundedSemaphore, Lock
from accounts import authenticate, AccountError
import mimetypes
from urllib.parse import urlsplit, unquote
import hmac
import json
import os
import re
import sqlite3
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer as _HTTPServer
from pathlib import Path

WEB = Path(__file__).parent / "web"
CAT = json.loads((WEB / "catalog.json").read_text())
DB = os.getenv("MISSION_DB", "mission.sqlite")
ROLES = ("author", "reviewer")


def validate_config():
    mode = os.getenv("MISSION_MODE", "local")
    if mode not in ("local", "controlled"):
        raise ValueError("MISSION_MODE doit valoir local ou controlled.")
    port = int(os.getenv("MISSION_PORT", "8765"))
    if not 1 <= port <= 65535:
        raise ValueError("MISSION_PORT invalide.")
    a, b = (os.getenv("MISSION_" + r.upper(), "") for r in ROLES)
    if not a or not b or a == b:
        raise ValueError(
            "Définir MISSION_AUTHOR et MISSION_REVIEWER avec deux clés distinctes."
        )
    admin = os.getenv("MISSION_SUPERADMIN")
    if admin and (admin in (a, b) or not re.fullmatch(r"[!-~]{32,128}", admin)):
        raise ValueError("MISSION_SUPERADMIN exige une clé distincte de 32 à 128 caractères ASCII visibles.")
    if mode == "controlled":
        if not all(re.fullmatch(r"[!-~]{32,128}", key) for key in (a, b)):
            raise ValueError("Clés de 32 à 128 caractères ASCII visibles requises.")
        origin = os.getenv("MISSION_ORIGIN", "")
        if not re.fullmatch(
            r"https://[a-zA-Z0-9][a-zA-Z0-9.-]*(?::[0-9]{1,5})?", origin
        ):
            raise ValueError(
                "MISSION_ORIGIN doit contenir une origine HTTPS sans chemin."
            )
        parts = urlsplit(origin)
        if parts.port == 0 or not all(
            re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?", label)
            for label in parts.hostname.split(".")
        ):
            raise ValueError("Hôte ou port HTTPS invalide.")
        if not (os.getenv("MISSION_LIVE") == "1" and os.getenv("DATABASE_URL")):
            db = Path(os.getenv("MISSION_DB", ""))
            if not db.is_absolute() or db.is_dir():
                raise ValueError("MISSION_DB doit nommer un fichier SQLite avec chemin absolu.")
            if any(db.resolve().is_relative_to(root.resolve())
                   for root in (WEB, WEB.parent / "mobile/build", WEB.parent / "public")):
                raise ValueError("La base doit rester hors des ressources publiques.")
    if os.getenv("MISSION_LIVE", "0") not in ("0", "1"):
        raise ValueError("MISSION_LIVE invalide.")
    if os.getenv("MISSION_LIVE") == "1":
        if mode != "controlled":
            raise ValueError("MISSION_LIVE exige le mode controlled.")
        from live_catalog import visas
        visas()
    reserved = [a, b, admin]
    for name in ("MISSION_ADMIN", "MISSION_SUPPORT"):
        key = os.getenv(name)
        if key:
            if key in reserved or not re.fullmatch(r"[!-~]{32,128}", key):
                raise ValueError("Chaque rôle exige une clé forte distincte.")
            reserved.append(key)
    if os.getenv("GENIUSPAY_ENABLED") == "1":
        if mode != "controlled" or os.getenv("MISSION_LIVE") != "1":
            raise ValueError("Paiements réservés au service HTTPS actif.")
        if os.getenv("GENIUSPAY_RETURN_URL") != origin + "/app/":
            raise ValueError("Adresse de retour incorrecte.")
        import billing
        if not billing.merchant_key().startswith("sk_live_") or not os.getenv(
            "GENIUSPAY_WEBHOOK_SECRET", "").startswith("whsec_"):
            raise ValueError("Compte marchand incomplet.")
    return port


class ThreadingHTTPServer(_HTTPServer):
    request_queue_size = 32
    """Bound concurrent connections before spawning worker threads."""

    def __init__(self, *args, **kwargs):
        self.slots = BoundedSemaphore(32)
        super().__init__(*args, **kwargs)

    def process_request(self, request, client_address):
        if not self.slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except Exception:
            self.slots.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.slots.release()


class RequestBudget:
    """Fixed 60-second windows, bounded state, no raw client address in logs."""

    def __init__(self):
        self.lock = Lock()
        self.buckets = {}
        self.start = time.monotonic()

    def consume(self, address, family, limit):
        with self.lock:
            now = time.monotonic()
            if now - self.start >= 60:
                self.buckets.clear()
                self.start = now
            key = (address, family)
            if key not in self.buckets and len(self.buckets) >= 16384:
                raise Problem(429, "Service saturé. Réessayez dans une minute.")
            n = self.buckets.get(key, 0) + 1
            self.buckets[key] = n
            check(n <= limit, "Trop de requêtes. Réessayez dans une minute.", 429)


budget = RequestBudget()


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
        doc["subject"] in CAT["subjects"] + CAT["technicalSubjects"] and doc["level"] in ["BEPC", "BAC"],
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
    if os.getenv("MISSION_LIVE") == "1" and os.getenv("DATABASE_URL"):
        import pg_store
        return pg_store.connect(os.environ["DATABASE_URL"])
    db = sqlite3.connect(DB, timeout=3)
    db.row_factory = sqlite3.Row
    db.execute("""CREATE TABLE IF NOT EXISTS versions (
      id TEXT, version INTEGER, revision INTEGER, state TEXT, content TEXT, note TEXT,
      PRIMARY KEY(id, version))""")
    db.execute("""CREATE TABLE IF NOT EXISTS lesson_audit(
      at INTEGER NOT NULL, role TEXT NOT NULL, action TEXT NOT NULL,
      lesson TEXT NOT NULL, version INTEGER NOT NULL, revision INTEGER NOT NULL
    )""")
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
    check(role == "reviewer" if review else role in ("author", "superadmin"), "Accès refusé.", 403)
    check(
        isinstance(uid, str)
        and (uid == "" or re.fullmatch(r"[A-Za-z0-9_-]{1,128}", uid))
        and type(rev) is int
        and 0 <= rev < 2**63 - 1,
        "Référence invalide.",
    )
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
    db.execute(
        "INSERT INTO lesson_audit VALUES (?,?,?,?,?,?)",
        (int(time.time()), role, action, uid, version, rev + 1),
    )
    return record(
        db.execute(
            "SELECT * FROM versions WHERE id=? AND version=?", (uid, version)
        ).fetchone()
    )


class Handler(BaseHTTPRequestHandler):
    timeout = 12
    server_version = "Mission"
    sys_version = ""
    request_id = ""
    operation = "request"

    def log_message(self, *args):
        # BaseHTTPRequestHandler includes raw request targets and untrusted data.
        pass

    def log_request(self, code="-", size="-"):
        event = {
            "time": int(time.time()),
            "request_id": self.request_id,
            "operation": self.operation,
            "status": int(code) if str(code).isdigit() else 0,
        }
        print(json.dumps(event, separators=(",", ":")), file=sys.stderr, flush=True)

    def client_ip(self):
        if self.controlled:
            raw=self.headers.get("X-Real-IP",self.client_address[0])
            check("%" not in raw, "Adresse invalide.", 400)
            return str(ip_address(raw))
        return self.client_address[0]

    def guard(self):
        self.request_id = uuid.uuid4().hex
        self.controlled = os.getenv("MISSION_MODE", "local") == "controlled"
        for k in (
            "Host",
            "Authorization",
            "Origin",
            "Content-Type",
            "Content-Length",
            "X-Real-IP",
            "X-Forwarded-Proto",
            "X-GeniusPay-Signature",
            "X-GeniusPay-Timestamp",
            "X-GeniusPay-Delivery",
        ):
            check(len(self.headers.get_all(k, [])) <= 1, "En-tête en double.", 400)
        check(
            "Transfer-Encoding" not in self.headers, "Encodage non pris en charge.", 400
        )
        host = self.headers.get("Host", "").lower()
        origin = self.headers.get("Origin")
        if self.controlled:
            expected = os.environ.get("MISSION_ORIGIN", "").lower()
            check(
                self.client_address[0] in ("127.0.0.1", "::1")
                and self.headers.get("X-Forwarded-Proto") == "https"
                and "https://" + host == expected,
                "Accès au proxy requis.",
                403,
            )
            self.client_ip()
        else:
            expected = "http://" + host
        if self.path.startswith("/api/"):
            self.operation = {
                "accounts": "account",
                "progress": "progress",
                "study": "study",
                "lessons": "catalog",
                "validate": "validate",
            }.get(self.path[5:], "api")
            check(
                origin is None or origin.lower() == expected,
                "Origine non autorisée.",
                403,
            )
            check(
                self.headers.get("Sec-Fetch-Site") != "cross-site",
                "Origine non autorisée.",
                403,
            )
            if not self.controlled:
                check(
                    re.fullmatch(
                        r"(?:localhost|127[.]0[.]0[.]1|\[::1\])(?::[0-9]{1,5})?", host
                    ),
                    "Hôte local requis.",
                    403,
                )
            budget.consume(self.client_ip(), "api", 300)
            if self.command != "GET":
                budget.consume(self.client_ip(), "writes", 120)

    def payload(self, maximum, mime):
        size = self.headers.get("Content-Length", "")
        check(re.fullmatch(r"[0-9]{1,10}", size), "Taille manquante ou invalide.", 400)
        length = int(size)
        check(0 < length <= maximum, "Taille invalide.", 413)

        if self.path != "/api/validate":
            check(
                self.headers.get_content_type() == mime,
                "Format de données incorrect.",
                415,
            )
        wire = self.rfile.read(length)
        check(len(wire) == length, "Corps incomplet.", 400)

        return wire.decode("utf-8")

    def body(self, maximum):
        wire = self.payload(maximum, "application/json")

        def unique(items):
            doc = dict(items)
            if len(doc) != len(items):
                raise ValueError("Doublon")
            return doc

        def invalid(_):
            raise ValueError("Nombre invalide")

        parsed = json.loads(
            wire, object_pairs_hook=unique, parse_constant=invalid
        )
        check(isinstance(parsed, dict), "Objet JSON attendu.", 400)
        json.dumps(parsed, ensure_ascii=False, allow_nan=False).encode()
        return parsed

    def dispatch(self, method):
        try:
            self.guard()
            method()
        except (Problem, AccountError) as e:
            self.respond(e.args[1], e.args[0])
        except (ValueError, RecursionError, OverflowError):
            self.respond("Requête invalide.", 400)
        except (TimeoutError, ConnectionError):
            self.close_connection = True
        except (sqlite3.Error, OSError):
            self.respond("Service temporairement indisponible.", 503)

    def do_GET(self):
        self.dispatch(self.read)

    def do_POST(self):
        self.dispatch(self.write)

    def do_PUT(self):
        self.dispatch(self.progress)

    def progress(self):
        check(self.path == "/api/progress", "Introuvable", 404)
        from progress import sync

        auth = self.headers.get("Authorization", "")
        data = self.body(256 * 1024) if self.command == "PUT" else None
        with closing(connect()) as db, db:
            result = sync(db, auth, data)
        self.respond(result)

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
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("X-Request-ID", self.request_id)
        if status == 401:
            self.send_header("WWW-Authenticate", 'Bearer realm="Mission"')
        if status == 429:
            self.send_header("Retry-After", "300")
        if self.controlled:
            self.send_header("Strict-Transport-Security", "max-age=31536000")

        if self.path.startswith("/app/"):
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self' blob: data:; script-src 'self' blob: 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
            )
        else:
            self.send_header(
                "Content-Security-Policy",
                "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'",
            )
        self.end_headers()
        self.wfile.write(result)

    def restricted_role(self, key):
        if not self.controlled or os.getenv("MISSION_LIVE") != "1":
            return self.role()
        expected = os.getenv("MISSION_" + key)
        auth = self.headers.get("Authorization", "")
        if not expected or not hmac.compare_digest(auth.encode(), ("Bearer " + expected).encode()):
            budget.consume(self.client_ip(), "invalid_role", 12)
            raise Problem(401, "Clé de service requise.")
        # Dedicated service key, mapped to the handler's internal reviewer permission.
        return "reviewer"

    def role(self):
        auth = self.headers.get("Authorization", "")
        if auth:
            for role in (ROLES if self.controlled else (*ROLES, "superadmin")):
                key = os.getenv("MISSION_" + role.upper())
                if key and hmac.compare_digest(
                    auth.encode(), ("Bearer " + key).encode()
                ):
                    return role
            budget.consume(self.client_ip(), "invalid_role", 12)
            raise Problem(401, "Clé incorrecte.")

    def read(self):
        if self.path == "/api/billing/notify":
            return self.respond({"status": "ok"})
        if self.path == "/healthz":
            self.operation = "health"
            return self.respond({"status": "ok"})
        if self.path == "/api/progress":
            return self.progress()
        if self.path == "/api/corrections":
            check(not self.controlled or os.getenv("MISSION_LIVE") == "1", "Introuvable.", 404)
            check(self.role() in ROLES, "Accès pédagogique requis.", 401)
            from live_catalog import review_papers
            return self.respond(review_papers())
        if self.path == "/references.json" and self.controlled and os.getenv("MISSION_LIVE") == "1":
            return self.respond((WEB.parent / "public/references.json").read_bytes())
        if self.path == "/api/premium" and self.controlled and os.getenv("MISSION_LIVE") == "1":
            from live_catalog import premium
            with closing(connect()) as db, db:
                rows = premium(db, self.headers.get("Authorization", ""), catalog(db, None))
            return self.respond(dict(role=None, lessons=rows))
        if self.path == "/api/lessons":
            role = self.role()
            with closing(connect()) as db, db:
                rows = catalog(db, role)
            if self.controlled and role is None:
                if os.getenv("MISSION_LIVE") == "1":
                    from live_catalog import released
                    rows = released(rows, "free")
                else:
                    from approvals import visible
                    rows = visible(rows)
            elif self.controlled and role:
                from approvals import digest
                for row in rows:
                    row["sha256"] = digest(row["content"])
            return self.respond(dict(role=role, lessons=rows))
        if self.path in ("/console.html", "/console.js", "/console.css", "/support.js") and (
            not self.controlled or os.getenv("MISSION_LIVE") == "1"
        ):
            path = WEB / self.path[1:]
            return self.respond(path.read_bytes(), mime=mimetypes.guess_type(path.name)[0])
        if self.controlled and not self.path.startswith("/app/"):
            raise Problem(404, "Introuvable")
        if re.fullmatch(r"/figures/bac-[0-9]+[.]png", self.path):
            path = WEB.parent / "mobile/assets" / self.path[1:]
            check(path.is_file(), "Graphique absent.", 404)
            return self.respond(path.read_bytes(), mime="image/png")
        if self.path == "/api/epreuves":
            import paper_catalog
            try:
                return self.respond(paper_catalog.read())
            except ValueError:
                raise Problem(503, "Catalogue temporairement indisponible.") from None
        if self.path == "/samples.json":
            return self.respond(
                (WEB.parent / "mobile/assets/lessons.json").read_bytes()
            )
        if self.path.startswith("/app/"):
            folder = "pilot" if self.controlled else "web"
            if self.controlled and os.getenv("MISSION_LIVE") == "1":
                folder = "live"
            base = (WEB.parent / "mobile/build" / folder).resolve()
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
                mime=mimetypes.guess_type(path.name)[0] or "application/octet-stream",
            )
        files = {
            "/support.js": ("support.js", "text/javascript"),
            "/archive.js": ("archive.js", "text/javascript"),
            "/bank.js": ("bank.js", "text/javascript"),
            "/bank.css": ("bank.css", "text/css"),
            "/lab.js": ("lab.js", "text/javascript"),
            "/lab.css": ("lab.css", "text/css"),
            "/": ("index.html", "text/html"),
            "/app.js": ("app.js", "text/javascript"),
            "/answers.js": ("answers.js", "text/javascript"),
            "/style.css": ("style.css", "text/css"),
            "/catalog.json": ("catalog.json", "application/json"),
            "/example.json": ("example.json", "application/json"),
            "/hill.svg": ("hill.svg", "image/svg+xml"),
        }
        check(self.path in files, "Introuvable", 404)
        name, mime = files[self.path]
        self.respond((WEB / name).read_bytes(), mime=mime)

    def write(self):
        auth = self.headers.get("Authorization", "")
        if self.path == "/api/lab-ai":
            import lab_ai
            budget.consume(self.client_ip(), "lab_ai", 8)
            body = self.body(2048)
            with closing(connect()) as db:
                result = lab_ai.handle(db, auth, body)
            return self.respond(result)
        if self.path == "/api/operations":
            import operations
            check(self.controlled and os.getenv("MISSION_LIVE") == "1","Accès réservé.",403)
            self.restricted_role("ADMIN")
            body = self.body(32768)
            with closing(connect()) as db, db:
                result = operations.handle(db, body)
            return self.respond(result)
        if self.path == "/api/study":
            import study_api
            body = self.body(4096)
            with closing(connect()) as db, db:
                result = study_api.handle(db, auth, body)
            return self.respond(result)
        if self.path == "/api/community":
            import community_api
            body = self.body(8192)
            role = self.restricted_role("ADMIN") if body.get("action") in (
                "admin", "adminDelete", "adminRevoke"
            ) else None
            with closing(connect()) as db, db:
                result = community_api.handle(db, auth, body, role)
            return self.respond(result)
        if self.path == "/api/support":
            import support_api
            body = self.body(32768)
            role = self.restricted_role("SUPPORT") if body.get("action") in ("queue", "reply") else None
            with closing(connect()) as db, db:
                result = support_api.handle(db, auth, body, role)
            return self.respond(result)
        if self.path == "/api/billing":
            import billing
            body = self.body(4096)
            if body.get("action") in ("create", "verify", "coupon"):
                budget.consume(self.client_ip(), "billing", 20)
            with closing(connect()) as db, db:
                can_sell = False
                if self.controlled and os.getenv("MISSION_LIVE") == "1":
                    from live_catalog import released
                    can_sell = billing.sales_enabled() and bool(released(catalog(db, None), "pass"))
                if body.get("action") == "create" and not can_sell:
                    raise Problem(503, "Aucun cours réservé disponible.")
                result = billing.handle(db, body, auth)
                if not can_sell:
                    result["enabled"] = False
            return self.respond(result)
        if self.path == "/api/billing/notify":
            import billing
            raw = self.payload(65536, "application/json")
            with closing(connect()) as db, db:
                result = billing.notify(db, raw, self.headers)
            return self.respond(result)
        if self.path == "/api/sources":
            check(not self.controlled, "Introuvable", 404)
            check(self.role() == "superadmin", "Accès super administrateur requis.", 403)
            import source_bank
            req = self.body(11_200_000)
            if req.get("action") in ("extract", "extractPaper"):
                budget.consume(self.client_ip(), "extract", 20)
            with closing(connect()) as db, db:
                try:
                    published = catalog(db, None) if req.get("action") in ("list", "read", "generate") else []
                    result = source_bank.handle(db, req, CAT["subjects"] + CAT["technicalSubjects"], published)
                    if "content" in result:
                        validate(result["content"])
                except ValueError as e:
                    raise Problem(422, str(e)) from None
            return self.respond(result)
        if self.path == "/api/accounts":
            body = self.body(4096)
            if body.get("action") == "erase":
                from privacy import erase
                budget.consume(self.client_ip(), "erase", 5)
                with closing(connect()) as db, db:
                    result = erase(db, auth, body)
                return self.respond(result)
            if body.get("action") in (
                "register",
                "login",
                "recover",
                "session",
                "logout",
            ):
                self.operation = body["action"]
            with closing(connect()) as db, db:
                response = authenticate(db, body, auth, self.client_ip())
            return self.respond(response)
        check(self.path in ("/api/lessons", "/api/validate"), "Introuvable", 404)
        role = self.role()
        check(role or self.path == "/api/validate", "Clé requise.", 401)
        req = self.body(1_000_000)
        if self.path == "/api/validate":
            validate(req, False)
            return self.respond(True)
        if req.get("action") in ("save", "submit", "publish", "return"):
            self.operation = req["action"]
        with closing(connect()) as db, db:
            result = change(db, role, req)
        self.respond(result)


if __name__ == "__main__":
    try:
        port = validate_config()
    except ValueError as exc:
        raise SystemExit(str(exc))
    os.umask(0o077)
    with ThreadingHTTPServer(("127.0.0.1", port), Handler) as http:
        http.serve_forever()
