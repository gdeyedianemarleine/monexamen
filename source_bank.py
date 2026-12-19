"""Private teaching sources. Only reviewed lessons leave the studio."""
import base64
import binascii
import hashlib
import json
import re
import time
from http.client import HTTPException
from urllib.parse import urldefrag, urlsplit
from urllib.request import HTTPRedirectHandler, build_opener
import uuid
from functools import lru_cache
from pathlib import Path
from threading import BoundedSemaphore

import paper_catalog

ROOT = Path(__file__).resolve().parent
SLOTS = BoundedSemaphore(2)
KINDS = ("Cours", "Exercice", "Devoir", "Quiz", "Sujet", "Corrigé")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def clean(value, limit):
    require(isinstance(value, str) and 0 < len(value.strip()) <= limit
            and len(value) <= limit and "\x00" not in value,
            f"Texte vide ou invalide (maximum {limit} caractères).")
    return value.strip()


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def download(reference):
    # Match the full reviewed reference, then fetch the catalogue URL only.
    link = next((r["reference"] for r in papers()["papers"] if r["reference"] == reference), None)
    require(link, "Choisissez un lien du catalogue.")
    url = urldefrag(link).url
    path = urlsplit(url).path.lower()
    name = "support" + (".pdf" if path.endswith("/file") else Path(path).suffix)
    start = time.monotonic()
    data = bytearray()
    try:
        with build_opener(NoRedirect).open(url, timeout=10) as response:
            while chunk := response.read(64 * 1024):
                data.extend(chunk)
                require(len(data) <= 8 * 1024 * 1024, "Fichier trop grand. Importez un extrait.")
                require(time.monotonic() - start < 30, "Téléchargement trop long.")
    except (OSError, HTTPException):
        raise ValueError("Source indisponible. Importez le fichier ou collez un extrait.") from None
    return name, bytes(data)


def upload(request):
    name = clean(request.get("filename"), 255)
    encoded = clean(request.get("data"), 11_184_812)
    try:
        binary = base64.b64decode(encoded, validate=True)
    except (binascii.Error, ValueError):
        raise ValueError("Fichier mal encodé.") from None
    require(len(binary) <= 8 * 1024 * 1024, "Le fichier dépasse 8 Mio.")
    return name, binary


def extract_file(request):
    from document_extract import extract
    require(SLOTS.acquire(blocking=False), "Extraction occupée. Réessayez plus tard.")
    try:
        name, binary = (download(request.get("reference")) if request["action"] == "extractPaper" else upload(request))
        return {"text": clean(extract(name, binary), 200_000),
                "sha256": hashlib.sha256(binary).hexdigest()}
    finally:
        SLOTS.release()


def papers():
    results = []
    for row in json.loads(paper_catalog.read()):
        for doc in [row, *row.get("corrections", [])]:
            label = "" if doc is row else doc["kind"].capitalize() + " · "
            url = doc["url"]
            if doc.get("format") == "pdf" or url.lower().endswith(".pdf"):
                url += "#page=" + str(doc["page"])
            results.append(dict(title=label + row["title"], year=row["year"],
                                kind="Sujet" if doc is row else "Corrigé",
                                level=row["exam"], subject=row["subject"],
                                series=row["series"], reference=url))
    return {"papers": results}


@lru_cache(maxsize=1)
def models():
    return json.loads((ROOT / "mobile/assets/lessons.json").read_text(encoding="utf8"))


def lessons(published):
    for lesson in models():
        key = hashlib.sha256(json.dumps(lesson, sort_keys=True).encode()).hexdigest()
        yield "model:" + key, lesson
    for item in published:
        yield f"live:{item['id']}:{item['version']}", item["content"]


@lru_cache(maxsize=1)
def curriculum():
    return json.loads((ROOT / "mobile/assets/curriculum.json").read_text(encoding="utf8"))["lessons"]


@lru_cache(maxsize=1)
def series_by_digest():
    result = {}
    for name in ("technical", "extension", "release"):
        rows = json.loads((ROOT / "content" / (name + ".json")).read_text(encoding="utf8"))
        for digest, row in rows.items():
            if row.get("series"):
                result[digest] = ", ".join(row["series"])
    return result


def describe(key, lesson):
    series = "3e" if lesson["level"] == "BEPC" else "Non précisée"
    if key.startswith("live:") and lesson["level"] == "BAC":
        from approvals import digest
        series = series_by_digest().get(digest(lesson), series)
    if key.startswith("model:") and lesson["level"] == "BAC":
        scope = curriculum().get(lesson["title"], {}).get("scope", "")
        tracks = re.findall(r"\b(?:A1|A2|A|B|C|D|E|F1|F2|F3|F4|F|G1|G2|GC2)\b", scope)
        if tracks:
            series = ", ".join(dict.fromkeys(tracks))
    return dict(id=key, title=lesson["title"], reference=lesson["source"],
                level=lesson["level"], subject=lesson["subject"], kind="Cours",
                series=series)


def proposals():
    for row in json.loads(paper_catalog.read()):
        if "proposal" not in row:
            continue
        item = row["proposal"]
        yield dict(id="solution:" + item["id"] + ":" + row["series"],
                   level=row["exam"], subject=row["subject"], series=row["series"],
                   title="MISSION · " + row["year"] + " · " + row["title"], kind="Corrigé",
                   reference=row["url"] + "#page=" + str(row["page"]),
                   figure=item.get("figure"), limit=item.get("limit"),
                   text="Proposition MISSION à relire · Corrigé non officiel\n\n" +
                        (item["limit"] + "\n\n" if item.get("limit") else "") +
                        (row.get("warning", "") + "\n\n" if row.get("warning") else "") +
                        item["text"])


def source(db, lookup, key):
    key = clean(key, 180)
    if key.startswith("solution:"):
        result = next((item for item in proposals() if item["id"] == key), None)
        require(result, "Solution introuvable.")
        return result
    if key in lookup:
        lesson = lookup[key]
        text = "\n\n".join(b["data"]["text"] for b in lesson["blocks"])
        return dict(describe(key, lesson), text=text, lesson=lesson)
    row = db.execute("SELECT * FROM teaching_sources WHERE id=?", (key,)).fetchone()
    require(row, "Source introuvable. Actualisez la base.")
    return dict(row)


def validated(req, subjects):
    row = {k: clean(req.get(k), limit) for k, limit in (
        ("title", 180), ("subject", 100), ("level", 4), ("series", 32),
        ("kind", 16), ("reference", 500), ("text", 200_000))}
    require(row["subject"] in subjects and row["kind"] in KINDS,
            "Matière ou catégorie inconnue.")
    require((row["level"] == "BEPC" and row["series"] == "3e") or
            (row["level"] == "BAC" and row["series"] != "3e" and
             re.fullmatch(r"[\w .’/+-]+", row["series"])), "Examen ou série invalide.")
    return row


def store_source(db, row):
    row["id"] = "doc:" + uuid.uuid4().hex
    row["created"] = int(time.time())
    db.execute("""INSERT INTO teaching_sources VALUES
        (:id,:title,:subject,:level,:series,:kind,:reference,:text,:created)""", row)
    log(db, "save", [row["id"]], row["text"])


def member_path(value):
    """Metadata only. Never write files under an archive member's name."""
    name = clean(value, 450)
    require(not re.search(r'[\\:\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]', name)
            and all(p.strip() not in ("", ".", "..") for p in name.split("/"))
            and re.search(r"\.(pdf|docx?|png|jpe?g|webp)\Z", name, re.I),
            "Chemin ou type de document interdit.")
    return name


def save_archive(db, req, subjects):
    """Store reviewed excerpts as a transaction. Never persist binary content."""
    require(req.get("rights") is True and req.get("reviewed") is True,
            "Confirmez les droits, le classement et la relecture.")
    rows = req.get("items")
    require(type(rows) is list and 1 <= len(rows) <= 10, "Lot de 1 à 10 documents attendu.")
    name = clean(req.get("archive"), 180)
    require(name.lower().endswith(".zip") and not re.search(r'[\\/:\x00-\x1f]', name),
            "Nom d’archive invalide.")
    prepared, paths, hashes, pairs = [], set(), set(), {}
    for item in rows:
        require(type(item) is dict, "Fiche de document invalide.")
        path = member_path(item.get("path"))
        digest = clean(item.get("sha256"), 64)
        require(re.fullmatch("[a-f0-9]{64}", digest), "Empreinte de document invalide.")
        require(path.casefold() not in paths and digest not in hashes,
                "Deux documents identiques dans ce lot.")
        paths.add(path.casefold())
        hashes.add(digest)
        row = validated(item, subjects)
        tag = item.get("pair", "")
        require(isinstance(tag,str),"Lien invalide.")
        if tag:
            tag = clean(tag, 80)
            pairs.setdefault(tag, []).append(row)
        db_match = db.execute("""SELECT s.title FROM teaching_sources s
            JOIN source_archive a ON a.source_id=s.id
            WHERE a.sha256=? AND s.level=? AND s.series=? AND s.subject=? AND s.kind=?""",
            (digest, row["level"], row["series"], row["subject"], row["kind"])).fetchone()
        require(not db_match, f"Document déjà importé pour ce parcours ({path}).")
        prepared.append((row, path, digest, tag))
    require(sum(len(row["text"]) for row, *_ in prepared) <= 600_000,
            "Réduisez le lot à 600 000 caractères.")
    for group in pairs.values():
        require(len(group) == 2 and {r["kind"] for r in group} == {"Sujet", "Corrigé"}
                and len({(r["level"], r["subject"], r["series"]) for r in group}) == 1,
                "Chaque lien doit réunir un sujet et son corrigé, de même parcours et matière.")
    batch = uuid.uuid4().hex
    ids = []
    for row, path, digest, tag in prepared:
        store_source(db, row)
        db.execute("INSERT INTO source_archive VALUES (?,?,?,?,?,?)",
                   (row["id"], batch, name, path, digest, tag))
        ids.append(row["id"])
    log(db, "saveArchive", ids)
    return {"ids": ids}


def linked_sources(db, sources):
    """Use reviewed answers from the correction, never infer answers from a statement."""
    if len(sources) < 2:
        return sources
    grouped = {}
    for s in sources:
        if not s["id"].startswith("doc:"):
            continue
        row = db.execute("SELECT batch, pair FROM source_archive WHERE source_id=?",
                         (s["id"],)).fetchone()
        if row and row["pair"]:
            grouped.setdefault((row["batch"], row["pair"]), []).append(s)
    omitted = set()
    for pair in grouped.values():
        if len(pair) != 2:
            continue
        answer = next(s for s in pair if s["kind"] == "Corrigé")
        paper = next(s for s in pair if s["kind"] == "Sujet")
        omitted.add(paper["id"])
        answer["title"] = paper["title"][:65] + " + " + answer["title"][:65]
        answer["reference"] = paper["reference"] + " / " + answer["reference"]
    return [s for s in sources if s["id"] not in omitted]


def handle(db, req, subjects, published):
    db.execute("""CREATE TABLE IF NOT EXISTS teaching_sources (
        id TEXT PRIMARY KEY, title TEXT, subject TEXT, level TEXT, series TEXT,
        kind TEXT, reference TEXT, text TEXT, created INTEGER)""")
    db.execute("""CREATE TABLE IF NOT EXISTS source_log (
        stamp INTEGER, action TEXT, source_ids TEXT, digest TEXT)""")
    db.execute("""CREATE TABLE IF NOT EXISTS source_archive (
        source_id TEXT PRIMARY KEY, batch TEXT, archive TEXT, path TEXT,
        sha256 TEXT, pair TEXT)""")
    action = req.get("action")
    if action == "saveArchive":
        return save_archive(db, req, subjects)
    if action in ("extract", "extractPaper"):
        return extract_file(req)
    if action == "papers":
        return papers()
    if action == "save":
        require(req.get("rights") is True, "Confirmez les droits et la confidentialité.")
        row = validated(req, subjects)
        store_source(db, row)
        return {"id": row["id"]}
    if action == "delete":
        key = clean(req.get("id"), 180)
        require(key.startswith("doc:") and db.execute(
            "DELETE FROM teaching_sources WHERE id=?", (key,)).rowcount == 1,
            "Document introuvable ou protégé.")
        db.execute("DELETE FROM source_archive WHERE source_id=?", (key,))
        log(db, action, [key])
        return {"id": key}
    lookup = dict(lessons(published))
    if action == "list":
        items = [dict(r) for r in db.execute("""SELECT s.id,s.title,s.subject,s.level,s.series,s.kind,s.reference,
            a.archive,a.path,a.pair,a.batch,a.sha256 FROM teaching_sources s
            LEFT JOIN source_archive a ON a.source_id=s.id ORDER BY s.rowid DESC""")]
        items.extend({k: v for k, v in item.items() if k != "text"} for item in proposals())
        items.extend(describe(k, v) for k, v in lookup.items())
        return {"sources": items}
    if action == "read":
        return {"source": source(db, lookup, req.get("id"))}
    require(action == "generate", "Commande inconnue.")
    from activity_generator import generate
    keys, count, mode = req.get("ids"), req.get("count"), req.get("mode")
    require(isinstance(keys, list) and 1 <= len(keys) <= 10 and
            all(isinstance(k, str) for k in keys) and len(set(keys)) == len(keys),
            "Choisissez de 1 à 10 sources différentes.")
    require(type(count) is int and 1 <= count <= 10 and
            mode in ("exercice", "devoir", "quiz", "jeu"), "Format ou quantité invalide.")
    sources = [source(db, lookup, key) for key in keys]
    require(len({(s["subject"], s["level"]) for s in sources}) == 1,
            "Choisissez la même matière et le même examen.")
    require(sum(len(s["text"]) for s in sources) <= 600_000,
            "Les extraits sélectionnés dépassent 600 000 caractères.")
    content = generate(linked_sources(db, sources), mode, count)
    log(db, mode, keys, json.dumps(content, sort_keys=True))
    return {"content": content}


def log(db, action, ids, text=""):
    db.execute("INSERT INTO source_log VALUES (?,?,?,?)",
               (int(time.time()), action, json.dumps(ids), hashlib.sha256(text.encode()).hexdigest()))
