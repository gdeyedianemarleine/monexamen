"""Validate the editorial index before publication. Never fetch arbitrary URLs."""

import csv
import json
from pathlib import Path
import re
import sys
from urllib.parse import urlsplit

SOURCE = Path(__file__).resolve().parent / "content/dpfc/epreuves.json"
SERIES = ("A", "A1", "A2", "B", "C", "D", "E", "F", "F1", "F2", "F3", "F4", "G1", "G2", "GC2")
SOURCES = {"dpfc-ci.net", "ecole-ci.org", "www.fomesoutra.com", "fomesoutra.com"}
LIMIT = 4 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def document(item):
    url = item["url"]
    require(isinstance(url, str) and not re.search(r"[\s\\]", url), "URL incorrecte")
    link = urlsplit(url)
    require(
        link.scheme == "https" and link.netloc in SOURCES and len(link.path) > 1,
        "Source à vérifier",
    )
    require(type(item["page"]) is int and item["page"] > 0, "Page invalide")


def fields(item, names):
    for key in names.split():
        require(
            isinstance(item.get(key), str) and item[key].strip(), f"Champ {key} requis"
        )


def validate(rows):
    require(isinstance(rows, list) and rows, "Catalogue vide ou invalide")
    seen = set()
    for number, row in enumerate(rows, 1):
        try:
            require(isinstance(row, dict), "Objet attendu")
            fields(row, "exam series year subject title kind url")
            document(row)
            exam, series = row["exam"], row["series"]
            require(
                (exam == "BEPC" and series == "3e")
                or (exam == "BAC" and series in (*SERIES, "Non précisée")),
                "Série incorrecte",
            )
            require(row["kind"] in ("exemple", "format", "annale"), "Nature inconnue")
            if row["kind"] == "annale":
                fields(row, "session evidence")
                require(
                    series != "Non précisée"
                    and re.fullmatch(r"(19|20)[0-9]{2}", row["year"]),
                    "Session et série à authentifier",
                )
            if "warning" in row:
                fields(row, "warning")
            key = (exam, series, row["title"], row["url"], row["page"])
            require(key not in seen, "Référence en double")
            seen.add(key)
            supplements = row.get("corrections", [])
            require(type(supplements) is list, "Liste de corrigés attendue")
            for item in supplements:
                require(isinstance(item, dict), "Corrigé invalide")
                fields(item, "url kind note")
                document(item)
                require(
                    item["kind"] in ("corrigé", "barème", "corrigé partiel"),
                    "Nature du corrigé",
                )
                require(
                    type(item["end"]) is int and item["end"] >= item["page"],
                    "Pagination inversée",
                )
                if row["kind"] == "annale":
                    # Never infer a ministry endorsement from the host or the subject.
                    fields(item, "evidence")
        except (KeyError, ValueError) as error:
            raise ValueError(f"Fiche {number} · {error}") from error
    return rows


def attach_proposals(rows, solutions):
    """Join by exact scan, starting page, session, discipline and series."""
    keys = "series year subject url page".split()
    def identity(item):
        return tuple(item.get(k) for k in keys)

    available = {identity(r): r for r in rows if r["kind"] == "annale"}
    seen = set()
    for solution in solutions:
        fields(solution, "id text")
        sid = solution["id"]
        require(re.fullmatch(r"bac-[0-9]+", sid) and sid not in seen, "Identifiant de correction invalide")
        seen.add(sid)
        text = solution["text"]
        require(text.startswith("## ") and 300 <= len(text) <= 100000, "Correction à vérifier")
        require(solution.get("papers"), "Aucune épreuve associée")
        for entry in solution["papers"]:
            row = available.get(identity(entry))
            require(row is not None and "proposal" not in row, "Sujet absent ou corrigé en double")
            proposal = dict(id=sid, text=text)
            if "limit" in solution:
                fields(solution, "limit")
                proposal["limit"] = solution["limit"]
            if "figure" in solution:
                require(solution["figure"] == sid + ".png", "Figure inattendue")
                proposal["figure"] = solution["figure"]
            row["proposal"] = proposal
    return rows


def read(path=SOURCE):
    raw = Path(path).read_bytes()
    require(len(raw) <= LIMIT, "Catalogue trop volumineux")
    rows = validate(json.loads(raw))
    if Path(path).resolve() == SOURCE.resolve():
        proposals = json.loads(SOURCE.with_name("propositions.json").read_bytes())
        attach_proposals(rows, proposals)
        raw = (json.dumps(rows, ensure_ascii=False, indent=2) + "\n").encode()
        require(len(raw) <= LIMIT, "Catalogue enrichi trop volumineux")
    return raw


def coverage(rows, output):
    writer = csv.writer(output, lineterminator="\n")
    writer.writerow(
        [
            "Examen",
            "Série",
            "Sujets de session",
            "Sujets avec corrigé complet",
            "Exemples ou formats",
            "Exemples ou formats avec corrigé complet",
        ]
    )
    for series in ("3e", *SERIES, "Non précisée"):
        counts = [0, 0, 0, 0]
        for row in rows:
            if row["series"] != series:
                continue
            start = 0 if row["kind"] == "annale" else 2
            counts[start] += 1
            if any(c["kind"] == "corrigé" for c in row.get("corrections", [])):
                counts[start + 1] += 1
        writer.writerow(["BEPC" if series == "3e" else "BAC", series, *counts])


def missing(rows, output):
    writer = csv.writer(output, lineterminator="\n")
    writer.writerow(["Examen", "Série", "Session", "Discipline", "Sujet", "État", "Source"])
    for series in ("3e", *SERIES):
        items = [r for r in rows if r["kind"] == "annale" and r["series"] == series]
        if not items:
            writer.writerow(["BEPC" if series == "3e" else "BAC", series, "", "", "", "Sujets à identifier", ""])
        for r in items:
            supplements = r.get("corrections", [])
            if any(c["kind"] == "corrigé" for c in supplements):
                continue
            status = "Corrigé absent"
            if supplements:
                status = "Corrigé partiel" if any(c["kind"] == "corrigé partiel" for c in supplements) else "Barème seul"
            writer.writerow([r["exam"], series, r["session"], r["subject"], r["title"], status, r["url"]])


if __name__ == "__main__":
    report = missing if "--missing" in sys.argv else coverage
    report(json.loads(read()), sys.stdout)
