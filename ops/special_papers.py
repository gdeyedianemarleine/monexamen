"""List hosted technical BAC papers in the class reader, without publishing.

Run python3 ops/special_papers.py [index.json] to print the candidate JSON.
The class reader always opens the whole file at page 1. One record per hosted
file, with page references in the title, avoids duplicated or truncated readers.
"""
import argparse
from collections import defaultdict
import json
from pathlib import Path
import re

ASSETS = Path(__file__).resolve().parents[1] / "mobile" / "assets"
TRACKS = ("B", "F", "F1", "F2", "F3", "F4", "G1", "G2", "GC2")

# Each of these seven first pages explicitly names F1, F2, F3 and F4.
# The catalogue initially indexed only F1, F2, F4. Bind the additional
# attribution to the inspected binary, session AND first page of the paper.
_F3 = {
    "4029e41b41f4ff0225e402b064cdbdfd3d599cb1aa5f78df05d0890bc6fbc776": {1: "2026"},
    "f87ece3f182a69f166ff5b1afb47fba597d42c3fcf746dd2a6ac2ab61d43a8b5":
        {1: "2023", 3: "2022", 5: "2021", 7: "2020", 9: "2019"},
    "7680b0621c5e337b50766c27cf6005d6a612c14163d60dc9360f84e01aa5f6ea": {1: "2015"},
}


def _span(first, last):
    return str(first) if first == last else f"{first}–{last}"


def _describe(parts):
    subjects = {paper["subject"] for paper, _, _ in parts}
    if len(subjects) != 1:
        raise ValueError("Un recueil pluridisciplinaire exige une relecture.")
    subject = subjects.pop()
    tracks = set()
    papers = {}
    answers = {}
    for paper, item, meta in parts:
        first = item["page"]
        tracks.add(paper["series"])
        if item is paper:
            papers[first] = paper
            if (paper["series"] == "F1" and subject == "Mathématiques"
                    and _F3.get(meta["id"], {}).get(first) == paper["year"]
                    and "F3" in paper["evidence"]):
                tracks.add("F3")
        else:
            answers[first] = item

    row, _, meta = parts[0]
    series = [s for s in TRACKS if s in tracks]
    prefix = f"BAC {', '.join(series)}"
    if len(papers) > 1:
        starts = sorted(papers)
        sessions = [
            papers[n]["year"] + " p. " + _span(n, end - 1)
            for n, end in zip(starts, starts[1:] + [meta["pages"] + 1])
        ]
        title = f"{prefix} · {subject} · " + ", ".join(sessions)
    else:
        short = row["title"]
        if "BAC " in short:
            short = short.split(" · ")[-1] if short.startswith("BAC ") else subject
        title = f"{prefix} {row['year']} · {short}"
        if papers and row.get("warning") and not short.startswith("Sujet "):
            title += " · " + row["warning"]
        if papers and (row.get("proposal") or {}).get("limit", "").startswith("Scan"):
            title += " · Scan partiellement illisible"

    kind = "Annale"
    if answers:
        partial = all(a["kind"] != "corrigé" for a in answers.values())
        label = "Corrigé partiel" if partial else "Corrigé"
        refs = ", ".join(_span(p, answers[p]["end"]) for p in sorted(answers))
        title += f" · {label} p. {refs}"
        if not papers:
            kind = "Corrigé"
    return dict(id=meta["id"], pages=meta["pages"], title=title, subject=subject,
                kind=kind, level="BAC", series=series)


def documents(index):
    """Use only exact references present in the supplied local URL index.

    Missing sources are skipped. A different binary or impossible page span
    cannot inherit an existing paper's series attribution.
    """
    registered = json.loads((ASSETS / "documents.json").read_text(encoding="utf8"))
    papers = json.loads((ASSETS / "epreuves.json").read_text(encoding="utf8"))
    groups = defaultdict(list)
    for row in papers:
        if (row["exam"] != "BAC" or row["kind"] != "annale"
                or row["series"] not in TRACKS or not row.get("evidence")):
            continue
        for item in [row, *row.get("corrections", [])]:
            url = item["url"]
            if url not in index or url not in registered:
                continue
            meta = index[url]
            if (not isinstance(meta, dict) or not re.fullmatch("[0-9a-f]{64}", str(meta.get("id")))
                    or type(meta.get("pages")) is not int or not 1 <= meta["pages"] <= 10000
                    or any(meta[k] != registered[url][k] for k in ("id", "pages"))):
                raise ValueError(f"Index incohérent pour {url}")
            if not 1 <= item["page"] <= item.get("end", item["page"]) <= meta["pages"]:
                raise ValueError(f"Pagination incohérente pour {url}")
            groups[meta["id"]].append((row, item, meta))
    return [_describe(parts) for parts in groups.values()]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("index", nargs="?", type=Path, default=ASSETS / "documents.json")
    print(json.dumps(documents(json.loads(parser.parse_args().index.read_text(encoding="utf8"))),
                     ensure_ascii=False, indent=2))
