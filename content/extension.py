"""Assemble original material with a separate, inspectable curriculum index."""

import csv
import json

from .build import HERE, lesson
from .revision import add_revisions


def history():
    with (HERE / "histoire.tsv").open(encoding="utf-8") as file:
        for row in csv.reader(file, delimiter="|"):
            (
                page,
                title,
                topic,
                skill,
                course,
                example,
                question,
                right,
                wrong1,
                wrong2,
                gap,
                answer,
                why,
                task,
            ) = row
            level, scope = (
                ("BEPC", "Troisième") if int(page) < 10 else ("BAC", "Terminale")
            )
            history = page in ("8", "14")
            prompt = (
                "Situe les événements dans le temps et relève les acteurs."
                if history
                else "Relève les territoires, les activités et les échelles mentionnés."
            )
            activity = (
                "Fais une frise ou un tableau des acteurs. Place chaque fait à partir des indications du texte."
                if history
                else "Construis un schéma reliant les facteurs et les effets. Annote les flèches avec les éléments de l’exemple."
            )
            yield [
                f"8|{level}|{title}|15|{page}|{scope}|{topic}",
                skill + ".",
                f"Tu prépares une courte présentation sur « {topic} ». Ton groupe te demande de résoudre cette question. {question}",
                (
                    "Lire une chronologie et identifier un acteur historique."
                    if history
                    else "Lire des données et distinguer espace local et espace mondial."
                ),
                prompt,
                course,
                example,
                question + "|" + right,
                activity,
                task,
                course.split(". ")[0] + ".",
                "|".join([question, right, wrong1, wrong2, example]),
                "|".join([gap, answer, why]),
                "Reprends ce repère et justifie-le avec l’exemple. " + why,
                f"Explique à un camarade pourquoi « {wrong1} » ne répond pas à la question de départ.",
            ]


def additions():
    yield from history()
    for file in sorted((HERE / "additions").glob("*.txt")):
        for record in file.read_text().strip().split("\n\n"):
            yield record.splitlines()


def read(name):
    return json.loads((HERE / "dpfc" / (name + ".json")).read_text())


def assemble(docs):
    sources = {item["id"]: item for item in read("sources")}
    groups = read("progression")
    by_id = {entry["id"]: entry for entry in groups}
    notes = {entry["title"]: entry for entry in read("alignment")}
    index = {}
    for doc in docs:
        title = doc["title"]
        entry = notes[title]
        scope = list(dict.fromkeys(by_id[id]["scope"] for id in entry["references"]))
        index[title] = dict(
            status=entry["status"],
            scope=", ".join(scope),
            topic=entry["analysis"],
            urls=entry["urls"],
        )
    for lines in additions():
        category, level, title, num, page, scope, topic = lines[0].split("|")
        source = sources[f"D{int(num):02d}"]
        lines[0] = "|".join([category, level, title])
        doc = lesson("\n".join(lines), len(docs))
        if not (
            source["subject"] == doc["subject"]
            and 1 <= int(page) <= source["pages"]
            and title not in index
        ):
            raise ValueError(lines[0])
        url = source["url"] + "#page=" + page
        doc["source"] = (
            f"Atelier original · Progression DPFC 2026–2027 · {source['id']} p. {page} · {scope} · {topic}"
        )
        index[title] = dict(status="atelier", scope=scope, topic=topic, urls=[url])
        docs.append(doc)
    add_revisions(docs,groups,index)
    return dict(lessons=index, progression=groups)
