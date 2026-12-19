"""Export a reviewable curriculum map for the bundled lessons."""

from pathlib import Path
import csv
from prepare import bundle

LABEL = {
    "revision":"Révision ciblée",
    "direct": "Point du programme repéré",
    "appui": "Activité d’appui",
    "non_repere": "Correspondance non repérée",
    "atelier": "Atelier original relié à la progression",
}


def export(target):
    docs, refs = bundle()
    with target.open("w", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(
            [
                "Discipline",
                "Examen",
                "Leçon",
                "Compétence travaillée",
                "Questions corrigées",
                "Classe ou série",
                "Rattachement éditorial",
                "Analyse ou notion",
                "PDF et pages à consulter",
                "Validation",
            ]
        )
        for doc in docs:
            ref = refs["lessons"][doc["title"]]
            count = sum("points" in b["settings"] for b in doc["blocks"])
            writer.writerow(
                [
                    doc["subject"],
                    doc["level"],
                    doc["title"],
                    doc["skill"],
                    count,
                    ref["scope"],
                    LABEL[ref["status"]],
                    ref["topic"],
                    " ".join(ref["urls"]),
                    "À relire",
                ]
            )


if __name__ == "__main__":
    export(Path(__file__).parent / "content/dpfc/catalogue.csv")
