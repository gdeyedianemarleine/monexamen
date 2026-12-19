"""Construit les données v1 sans importer de données externes."""

import csv
import io
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
SUBJECTS = json.loads((HERE.parent / "web/catalog.json").read_text(encoding="utf-8"))[
    "subjects"
]


def block(kind, text, **data):
    points = {"gap": 1, "choice": 2}.get(kind)
    return {
        "id": kind,
        "type": kind,
        "schema": 1,
        "alt": "",
        "settings": {"points": points} if points else {},
        "data": {"text": text, **data},
    }


def lesson(raw, index):
    (
        meta,
        skill,
        situation,
        prior,
        discovery,
        theory,
        example,
        card,
        guided,
        practice,
        summary,
        choice,
        gap,
        remedy,
        follow,
    ) = raw.splitlines()
    category, level, title = meta.split("|")
    front, back = card.split("|")
    question, correct, distractor, other, feedback = choice.split("|")
    options = [distractor, other]
    position = (2 * index + index // 3 + len(title)) % 3
    options.insert(position, correct)
    statement, answer, solution = gap.split("|")
    return {
        "schema": 1,
        "subject": SUBJECTS[int(category) - 1],
        "level": level,
        "title": title,
        "skill": skill,
        "source": "MISSION BEPC & BAC · Atelier original à relire · Référentiel et séries à confirmer",
        "blocks": [
            block("situation", situation),
            block("objective", skill),
            block("prior", prior),
            block("discovery", discovery),
            block("text", theory),
            block("example", example),
            block("card", front, answer=back),
            block("guided", guided),
            block("practice", practice),
            block("summary", summary),
            block(
                "choice", question, answer=position, options=options, feedback=feedback
            ),
            block("gap", statement, answer=answer, feedback=solution),
            block("remedy", remedy),
            block("next", follow),
        ],
    }


def collect():
    lessons = []
    for file in sorted(HERE.glob("[0-9][0-9]-*.txt")):
        for raw in file.read_text(encoding="utf-8").strip().split("\n\n"):
            try:
                lessons.append(lesson(raw, len(lessons)))
            except ValueError as error:
                raise ValueError(f"{file.name} {raw.splitlines()[0]}") from error
    return lessons


def coverage(lessons):
    """Inventaire de travail, indépendant des validations des équipes pédagogiques."""
    result = io.StringIO()
    writer = csv.writer(result, lineterminator="\n")
    writer.writerow(
        [
            "Classe cible",
            "Examen",
            "Série",
            "Discipline",
            "Atelier",
            "Compétence",
            "Prérequis",
            "État",
        ]
    )
    for doc in lessons:
        bepc = doc["level"] == "BEPC"
        prerequisite = next(
            b["data"]["text"] for b in doc["blocks"] if b["type"] == "prior"
        )
        writer.writerow(
            [
                "Troisième" if bepc else "Terminale",
                doc["level"],
                "Sans objet" if bepc else "À confirmer",
                doc["subject"],
                doc["title"],
                doc["skill"],
                prerequisite,
                "À relire et à rattacher au référentiel",
            ]
        )
    return result.getvalue()


if __name__ == "__main__":
    data = collect()
    path = HERE / "lessons.json"
    tmp = path.with_suffix(".tmp")
    tmp.write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    tmp.replace(path)
    (HERE / "couverture.csv").write_text(
        coverage(data), encoding="utf-8-sig", newline=""
    )
    print(len(data), "leçons")
