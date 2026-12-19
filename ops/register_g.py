"""Add verified scans and original solutions to a fresh, staged web build."""
from pathlib import Path
import argparse
from collections import defaultdict
import hashlib
import json
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
SOLUTIONS = {
    "28048": "g1_2026", "28049": "g2_2026", "28050": "eco_g_2026",
    "20716": "g2_2020", "20717": "g2_2019", "1160": "g1_2011",
    "788": "cmc_2011", "787": "cmc_2010",
}


def source_rows():
    return json.loads((ROOT / "content/g_archives.json").read_text(encoding="utf8"))


def group(row):
    return row["subject"], row["year"], tuple(row["series"])


def render(path, dest, numbers):
    import fitz
    with fitz.open(path) as doc:
        for i, n in enumerate(numbers, 1):
            page = doc[n-1]
            rotate = {("28049", 5): 180, ("27602", 20): 90}.get((path.stem, n), 0)
            size = 1650 / max(page.rect.width, page.rect.height)
            matrix = fitz.Matrix(size, size).prerotate(rotate)
            pix = page.get_pixmap(matrix=matrix, alpha=False, annots=False, colorspace=fitz.csRGB)
            (dest / f"{i}.jpg").write_bytes(pix.tobytes("jpeg", jpg_quality=83))


def add_scans(public, sources):
    docs = public / "documents"
    index = json.loads((docs / "index.json").read_text())
    refs = json.loads((public / "references.json").read_text())
    classes = json.loads((docs / "classes.json").read_text())
    groups = defaultdict(list)
    for row in source_rows():
        if not re.fullmatch(r"[0-9]+[.]pdf", row["file"]):
            raise ValueError("Nom non conforme")
        groups[row["file"]].append(row)
    answers = {}
    papers = []
    for name, rows in groups.items():
        path = sources / name
        sha = hashlib.sha256(path.read_bytes()).hexdigest()
        url = rows[0]["url"]
        if url in index or any(r["sha256"] != sha or r["url"] != url for r in rows):
            raise ValueError(name)
        pages = []
        for r in rows:
            numbers = list(range(r["first"], r["last"]+1))
            if name == "20714.pdf" and r["kind"] == "Corrigé":
                numbers.remove(5)
                numbers.insert(0, 5)
            r["start"] = len(pages)+1
            pages.extend(numbers)
            r["end"] = len(pages)
        key = hashlib.sha256((sha + str(pages) + "g-v1").encode()).hexdigest()
        folder = docs / key
        folder.mkdir()
        render(path, folder, pages)
        index[url] = dict(id=key, pages=len(pages))
        for r in rows:
            part = key
            count = r["end"]-r["start"]+1
            if count != len(pages):
                part = hashlib.sha256(f"{key}:{r['start']}:{r['end']}".encode()).hexdigest()
                (docs / part).mkdir()
                for i in range(count):
                    shutil.copyfile(folder / f"{r['start']+i}.jpg", docs / part / f"{i+1}.jpg")
            classes.append(dict(id=part, pages=count, level="BAC", **{
                k:r[k] for k in ("title","series","subject","kind")}))
            if r["kind"] == "Annale":
                papers.append(r)
            else:
                partial = "partiel" in r["title"]
                answers[group(r)] = dict(url=url, page=r["start"], end=r["end"],
                    kind="corrigé partiel" if partial else "corrigé",
                    note=r["title"] + " · Scan du barème, diffusion tierce.",
                    evidence=f"Barème de la session {r['year']} aux pages {r['first']} à {r['last']} du fichier source.")
    for r in papers:
        correction = answers.get(group(r))
        for code in r["series"]:
            entry = dict(exam="BAC", series=code, year=r["year"], subject=r["subject"],
                         title=r["title"], session="Session " + r["year"], kind="annale",
                         url=r["url"], page=r["start"], corrections=[correction] if correction else [],
                         evidence=f"En-tête R.C.I. du sujet, session {r['year']}, série {code}, page {r['first']} du scan source.")
            if Path(r["file"]).stem in SOLUTIONS:
                entry["warning"] = "Voir aussi le corrigé pédagogique MISSION dans Documents de classe."
            refs.append(entry)
    return classes, index, refs


def add_solutions(classes, docs, solutions):
    import fitz
    for row in source_rows():
        name = SOLUTIONS.get(Path(row["file"]).stem)
        if row["kind"] != "Annale" or not name:
            continue
        path = solutions / ("corrige_" + name + ".pdf")
        key = hashlib.sha256(path.read_bytes()).hexdigest()
        (docs / key).mkdir()
        with fitz.open(path) as doc:
            pages = len(doc)
        render(path, docs / key, range(1, pages+1))
        classes.append(dict(id=key, title=row["title"].replace("Annale", "Corrigé MISSION non officiel"),
                            kind="Corrigé", level="BAC", subject=row["subject"], series=row["series"], pages=pages))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("public", "sources", "solutions"):
        parser.add_argument(key, type=Path)
    args = parser.parse_args()
    docs = args.public / "documents"
    classes, index, refs = add_scans(args.public, args.sources)
    add_solutions(classes, docs, args.solutions)
    for output, data in [(args.public/"references.json", refs), (docs/"classes.json", classes),
                         (docs/"index.json", index)]:
        output.write_text(json.dumps(data, ensure_ascii=False), encoding="utf8")
    print(len(classes), len(index), len(refs))
