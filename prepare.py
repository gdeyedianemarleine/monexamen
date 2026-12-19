"""Prépare les supports locaux sans passer par la publication éditoriale."""

from pathlib import Path
import json
from server import validate
from content.extension import assemble

ROOT = Path(__file__).resolve().parent
TARGET = ROOT / "mobile/assets/lessons.json"
MODELS = {
    "Lentilles et foyer": (
        "lens",
        "Fais varier la distance entre la lentille et l’écran. Repère la position où le faisceau converge.",
    ),
    "Réseaux alimentaires": (
        "foodweb",
        "Modifie le nombre de prédateurs et observe l’évolution de la population de chenilles.",
    ),
    "Loi d’Ohm et puissance": (
        "ohm",
        "À tension constante, double la résistance puis compare les intensités.",
    ),
    "Projectile et énergie mécanique": (
        "projectile",
        "Le simulateur utilise 1 kg et g = 9,81 m/s². Ses résultats numériques diffèrent du calcul précédent. Compare la portée de deux tirs de même vitesse à 30° et à 60°.",
    ),
    "Dérivée et tangente": (
        "derivative",
        "Explore le signe de la dérivée en déplaçant le point de contact.",
    ),
}


ALTERNATIVES = {
    "lens": "Pour des rayons parallèles, le point de convergence est au foyer. À 25 cm de focale, le diamètre de la tache est minimal à 25 cm de la lentille.",
    "foodweb": "Le manioc nourrit les chenilles, elles-mêmes consommées par des oiseaux et des lézards. Dans ce modèle fictif, retirer les oiseaux réduit la prédation. Le nombre de chenilles augmente par rapport au scénario témoin.",
    "ohm": "Sous 6 V, une résistance de 20 Ω donne 0,30 A et 1,80 W. En passant à 40 Ω, on obtient 0,15 A et 0,90 W.",
    "projectile": "Sans frottement et à hauteur initiale et finale égales, les angles complémentaires 30° et 60° donnent la même portée à vitesse initiale égale. Le tir à 60° monte plus haut et dure plus longtemps.",
    "derivative": "Pour f(x) = x³ − ax, la pente vaut 3x² − a. Lorsque a est positif, elle s’annule en −√(a/3) et √(a/3). Elle est négative entre ces deux abscisses et positive à l’extérieur.",
}


def bundle():
    lessons = json.loads((ROOT / "content/lessons.json").read_text())
    tasks = json.loads((ROOT / "content/ateliers.json").read_text())
    extra = {
        title: (question, options, answer, feedback)
        for title, question, options, answer, feedback in tasks
    }
    if len(extra) != len(tasks):
        raise ValueError("Titre d’atelier en double")
    included = set()
    for lesson in lessons:
        title = lesson["title"]
        if title in MODELS:
            model, prompt = MODELS[title]
            included.add(model)
            blocks = lesson["blocks"]
            pos = next(i for i, b in enumerate(blocks) if b["type"] == "example")
            blocks.insert(
                pos + 1,
                dict(
                    id="lab-" + model,
                    schema=1,
                    type="lab",
                    data={"text": prompt},
                    settings={"model": model},
                    alt=ALTERNATIVES[model],
                ),
            )
        if title in extra:
            question, options, answer, feedback = extra.pop(title)
            blocks = lesson["blocks"]
            index = next(i for i, b in enumerate(blocks) if b["type"] == "remedy")
            blocks.insert(
                index,
                dict(
                    id="atelier",
                    type="choice",
                    schema=1,
                    alt="",
                    settings=dict(points=1),
                    data=dict(
                        text=question, options=options, answer=answer, feedback=feedback
                    ),
                ),
            )
            lesson["source"] += " · Question complémentaire du cahier, p. 28–31"
        validate(lesson)
    if extra:
        raise ValueError(f"Leçons manquantes {list(extra)}")
    if len(included) != len(MODELS):
        raise ValueError(f"Simulations trouvées : {included}")
    references = assemble(lessons)
    for lesson in lessons:
        validate(lesson)
    return lessons, references


def prepare():
    return bundle()[0]


if __name__ == "__main__":
    lessons, references = bundle()
    TARGET.with_name("epreuves.json").write_bytes((ROOT / "content/dpfc/epreuves.json").read_bytes())
    TARGET.with_name("curriculum.json").write_text(
        json.dumps(references, ensure_ascii=False, indent=2) + "\n"
    )
    TARGET.write_text(json.dumps(lessons, ensure_ascii=False, indent=2) + "\n")
    print(len(lessons), "leçons,", len(MODELS), "simulations")
