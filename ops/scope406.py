"""Périmètres de série imprimés dans les guides, sans décision de validation.

À appliquer aux constats de dpfc_base.audit avant la comparaison des profils
dans national_review. Les en-têtes de discipline complètent seulement les
références thématiques déjà contrôlées pour la même version du cours.
"""
import json
from pathlib import Path

from approvals import digest
from .reinforcement import TARGETS

_ROOT = Path(__file__).resolve().parents[1] / "content/dpfc"
_GUIDEBOOK = json.loads((_ROOT / "base_guides.json").read_bytes())
_GUIDES = {g["id"]: g["url"] for g in _GUIDEBOOK["guides"]}
_SOURCES = {s["id"]: s["url"] for s in json.loads((_ROOT / "sources.json").read_bytes())}

# Deux rappels de langue documentés par D10, sans page de compétence
# distincte dans G07. La page 6 établit le régime de la discipline seulement.
_D10_ONLY = {
    24: "032182724378b959a633961c6347b87d",
    99: "1c2f616f5fd7742cbe2f92259542b608",
}


_PC = ("https://dpfc-ci.net/modules_dpfc/modules_2025/"
       "Physique-Chimie_Modules%20de%20Formation%20-%20DEEP%202025.pdf")
# P. 105 porte l’en-tête C-E. Les autres pages donnent les questions et corrigés.
_RLC = ((107, 109, 110), "détermination de l’impédance d’un circuit RLC série")
_PERIOD = ((107, 109), "lecture de la période d’une tension à l’oscilloscope")
_UNIFORM = ((108, 111, 112), "mouvement rectiligne uniforme et loi horaire sur l’axe horizontal")
_EXAMPLES = {
    "Du pH à la concentration": ((108,), "concentration en ions oxonium à partir du pH"),
    "Reconnaître les fonctions organiques": ((106, 109), "identification des fonctions chimiques"),
    "Mesurer une période": _PERIOD,
    "Conversions de ms en µs": _PERIOD,
    "Conversions de mA en µA": _RLC,
    "Conversions de mV en µV": _RLC,
    "Circuit": _RLC,
    "Pesanteur": ((108, 112), "équation horaire du projectile en pesanteur uniforme"),
    "Prévoir le mouvement d’un mobile": ((108, 111), "mouvement sans frottement sur la portion horizontale"),
    "Vitesse": _UNIFORM,
    "Conversions de cm en mm": _UNIFORM,
}


def _example(row, ref):
    doc = row["content"]
    target = TARGETS.get(row.get("id"))
    if (not target or target[2] != "Atelier" or ref.get("status") != "partiel"
            or doc.get("subject") != "Physique-Chimie" or target[3] != ["C", "D", "E"]
            or row.get("series") != target[3] or digest(doc) != target[1]):
        return ref
    example = _EXAMPLES.get(doc["title"].partition(" · ")[0])
    if not example:
        return ref
    pages, skill = example
    header = _PC + "#page=105"
    if header in ref["urls"]:
        return ref
    note = (f" Sujet type C–E de 2021 repris par la DPFC en 2025 — {skill}. "
            "Cet exemple d’évaluation ne confirme pas la progression annuelle de E.")
    return dict(ref, topic=ref["topic"] + note,
                urls=[*ref["urls"], header, *[f"{_PC}#page={n}" for n in pages]])


def enrich(row, ref):
    """Conserver le statut et la visibilité, compléter les séries attestées."""
    doc = row.get("content", {})
    if doc.get("level") == "BAC" and row.get("series"):
        return _example(row, ref)
    if (doc.get("level") != "BAC" or ref.get("tracks")
            or ref.get("status") not in ("direct", "partiel")):
        return ref
    number = row.get("order")
    entry = _GUIDEBOOK["matches"].get(str(number))
    urls = ref["urls"]
    if doc.get("subject") == "Histoire-Géographie":
        guide = "G08"
        if number in {31, *range(65, 74), 263, 264, 265, 409} and _SOURCES["D15"] + "#page=14" in urls:
            page, chapter = 7, "d’histoire"
        elif number in {32, *range(74, 81), 266, 410} and _SOURCES["D15"] + "#page=15" in urls:
            page, chapter = 24, "de géographie"
        else:
            return ref
        note = f"Le guide {chapter} cite A, C et D p. {page}."
    elif doc.get("subject") == "Espagnol":
        if not any(_SOURCES["D10"] + f"#page={n}" in urls for n in (10, 11)):
            return ref
        guide, page = "G07", 6
        note = "Le régime pédagogique p. 6 cite A ainsi que C et D en option."
    else:
        return ref

    key = row.get("id")
    if not key or key != digest(doc)[:32]:
        return ref
    if entry:
        if (entry["id"] != key or entry["guide"] != guide or
                not all(_GUIDES[guide] + f"#page={n}" in urls for n in entry["pages"])):
            return ref
    elif guide != "G07" or _D10_ONLY.get(number) != key:
        return ref

    topic = ref["topic"].removesuffix(" La page de terminale ne distingue pas les séries.")
    # La p. 8 n'indique pas de série, la p. 6 du même guide les énumère.
    topic = topic.replace("Le guide présente le monde hispanique sans indiquer les séries de terminale concernées.",
                          "La page 8 présente le monde hispanique.")
    return dict(ref, topic=f"{topic} {note} Le périmètre vient du guide antérieur à la progression 2026–2027.",
                urls=list(dict.fromkeys([*urls, _GUIDES[guide] + f"#page={page}"])),
                tracks=["A", "C", "D"])
