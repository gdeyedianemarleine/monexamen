"""Build printable specialist booklets and offline-rendered pages for the class reader."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import fitz
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import simpleSplit
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import tech_lessons
from content import extension_series, spec_bati, spec_elec, spec_gestion
from ops.special_papers import documents

SUBJECTS = dict(B="Économie et gestion", F="Technologie et physique appliquée",
                F1="Mécanique", F2="Électronique", F3="Électrotechnique",
                F4="Génie civil", G1="Gestion administrative", G2="Comptabilité",
                GC2="Mathématiques")
INK, SOFT, WHITE = "#172343", "#485974", "#ffffff"


def print_book(path, code, lessons, accent):
    c = Canvas(str(path), pagesize=(595, 842), invariant=1)
    c.setTitle(f"MISSION • Terminale {code} • {SUBJECTS[code]}")
    c.setAuthor("MISSION BEPC & BAC")

    def box(x, y, w, h, color, radius=0):
        c.setFillColor(HexColor(color))
        c.roundRect(x, y, w, h, radius, fill=1, stroke=0)

    def label(y, text, size=11, color=INK, bold=False, x=38):
        font = "MB" if bold else "MR"
        if pdfmetrics.stringWidth(text, font, size) + x > 570:
            raise ValueError(f"Ligne trop longue : {text}")
        c.setFillColor(HexColor(color))
        c.setFont(font, size)
        c.drawString(x, y, text)

    def start(section):
        box(0, 786, 595, 56, INK)
        label(807, "MISSION     /     BAC   " + code, 14, WHITE, True)
        label(808, section, 10, WHITE, True, 371)
        box(38, 47, 519, 1, "#CDD9EA")
        note = "Appui transversal" if code in ("F", "GC2") else "Entraînement complémentaire"
        label(27, note + "   •   Sans visa institutionnel", 9, SOFT)
        label(27, f"{c.getPageNumber():02}   /   {len(lessons)*2+1:02}", 10, accent, True, 509)

    start("SOMMAIRE")
    box(38, 641, 519, 118, accent, 16)
    label(718, "TERMINALE    /    " + code, 13, WHITE, True, 59)
    label(677, SUBJECTS[code], 22, WHITE, True, 59)
    label(610, "Commence par la fiche, puis réponds aux deux questions sans regarder la correction.", 10.5)
    label(588, "Pour le quiz interactif, recherche le titre de la fiche dans Explorer → Cours.", 10.5)
    label(546, "THÈME", 10, accent, True)
    label(546, "FICHE     CORRIGÉ", 10, accent, True, 446)
    for i, lesson in enumerate(lessons):
        y = 517 - i * 30
        if i % 2 == 0:
            box(33, y-9, 529, 27, "#F0F4FA", 6)
        title = lesson["title"]
        size = min(11, 394 / pdfmetrics.stringWidth(title, "MR", 1))
        label(y, title, size)
        label(y, str(i+2), 11, accent, True, 459)
        label(y, str(i+2+len(lessons)), 11, accent, True, 515)
    c.showPage()

    for answers in (False, True):
        for n, doc in enumerate(lessons, 1):
            blocks = {b["type"]: b["data"] for b in doc["blocks"]}
            q, gap = blocks["choice"], blocks["gap"]
            correct = q["answer"]
            choice = "\n".join(
                f"{chr(65+j)}.   {a}" for j, a in enumerate(q["options"]))
            sections = [
                ("SITUATION", blocks["situation"]["text"]),
                ("MÉTHODE", blocks["text"]["text"]),
                ("EXEMPLE RÉSOLU", blocks["example"]["text"]),
                ("01    CHOISIS UNE RÉPONSE", q["text"] + "\n" + choice),
                ("02    À TOI DE CALCULER OU DE RÉDIGER", gap["text"]),
            ] if not answers else [
                ("01    QUESTION À CHOIX MULTIPLE", q["text"]),
                ("RÉPONSE " + chr(65+correct), q["options"][correct] + "\n" + q["feedback"]),
                ("02    RÉPONSE COURTE", gap["text"]),
                ("SOLUTION", str(gap["answer"]) + "\n" + gap["feedback"]),
                ("À RETENIR", blocks["summary"]["text"]),
            ]
            start(("CORRIGÉ" if answers else "FICHE") + f"     /     {n:02}")
            c.bookmarkPage(str(c.getPageNumber()))
            c.addOutlineEntry(("Corrigé • " if answers else "") + doc["title"], str(c.getPageNumber()))
            y = 742
            for line in simpleSplit(doc["title"], "MB", 19, 515):
                label(y, line, 19, INK, True)
                y -= 25
            y -= 12
            for size in (14, 13, 12, 11, 10, 9):
                groups = [(name, simpleSplit(body, "MR", size, 502)) for name, body in sections]
                space = y - 60 - sum(30 + size*1.36*len(lines) for _, lines in groups)
                if space >= 0:
                    break
            if space < 0:
                raise ValueError(doc["title"])
            for name, lines in groups:
                box(38, y-2, 4, 13, accent, 2)
                label(y, name, 10, accent, True, 51)
                y -= 21
                for line in lines:
                    label(y, line, size, INK, False, 51)
                    y -= size*1.36
                y -= 9 + min(21, space / len(groups))
            c.showPage()
    c.save()


def build(root, images, fonts):
    for key, suffix in (("MR", ""), ("MB", "-Bold")):
        pdfmetrics.registerFont(TTFont(key, str(fonts / f"DejaVuSans{suffix}.ttf")))
    root.mkdir(parents=True, exist_ok=True)
    rows = (tech_lessons.collection() + extension_series.collection() + spec_bati.collection()
            + spec_elec.collection() + spec_gestion.collection())
    records = []
    for i, code in enumerate(SUBJECTS):
        lessons = [r["content"] for r in rows if r["series"] == [code]]
        if len(lessons) != 15 or len({d["title"] for d in lessons}) != 15:
            raise ValueError(code)
        path = root / f"MISSION-Terminale-{code}.pdf"
        print_book(path, code, lessons, ("#3934B5", "#007764", "#15569C")[i%3])
        key = hashlib.sha256(path.read_bytes()).hexdigest()
        folder = images / key
        folder.mkdir(exist_ok=True, parents=True)
        with fitz.open(path) as book:
            for n, page in enumerate(book, 1):
                pix = page.get_pixmap(matrix=fitz.Matrix(1.8, 1.8), alpha=False)
                (folder / f"{n}.jpg").write_bytes(pix.tobytes("jpeg", jpg_quality=82))
            title = ("Appui transversal" if code in ("GC2", "F") else "Cahier de révision")
            records.append(dict(id=key, title=f"{title} {code} · {SUBJECTS[code]} · 15 fiches et corrigés",
                                subject=SUBJECTS[code], level="BAC", series=[code], kind="Cours", pages=len(book)))
    (root / "cahiers.json").write_text(json.dumps(records, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("images", type=Path)
    parser.add_argument("--base", type=Path, help="Original classroom index before this extension")
    parser.add_argument("--fonts", type=Path, default=Path("/usr/share/fonts/truetype/dejavu"))
    args = parser.parse_args()
    build(args.output, args.images, args.fonts)

    if args.base:
        base = json.loads(args.base.read_text(encoding="utf8"))
        books = json.loads((args.output / "cahiers.json").read_text(encoding="utf8"))
        papers = documents(json.loads((args.images / "index.json").read_text(encoding="utf8")))
        merged = base + books + papers
        if len({item["id"] for item in merged}) != len(merged):
            raise ValueError("Document déjà présent dans la base")
        target = args.images / "classes.json"
        tmp = target.with_suffix(".new")
        tmp.write_text(json.dumps(merged, ensure_ascii=False), encoding="utf8")
        tmp.replace(target)
