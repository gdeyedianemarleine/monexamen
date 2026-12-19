"""Build an exact, separately activatable register for MISSION technical courses."""
from pathlib import Path
import hashlib
import json
from urllib.parse import urlsplit
from approvals import digest
from server import validate

INITIAL_TRACKS = ('B', 'F', 'F1', 'F2', 'F4', 'GC2')
TRACKS = (*INITIAL_TRACKS, 'F3', 'G1', 'G2')


def lesson(series, subject, title, skill, source, situation, course, example,
           question, options, explanation, prompt, answer, correction, summary):
    assert series in TRACKS and len(options) == 3
    u = urlsplit(source)
    if u.scheme != "https" or not u.hostname or u.username or u.password:
        raise ValueError(source)
    idx = hashlib.sha256(title.encode()).digest()[0] % len(options)
    options = list(options)
    options.insert(idx, options.pop(0))

    def block(kind, text, **data):
        return dict(id=kind, type=kind, schema=1, alt="", data=dict(text=text, **data),
                    settings={"points": 1} if kind in ("choice", "gap") else {})

    label = f"BAC {series} · " + ("Appui transversal" if series in ("F", "GC2") else "Entraînement MISSION")
    doc = dict(schema=1, subject=subject, level="BAC", title=title, skill=skill,
               source=f"{label} · {u.hostname} · Voir la référence du cours",
               blocks=[block("situation", situation), block("objective", skill),
                       block("text", course), block("example", example),
                       block("choice", question, options=options, answer=idx, feedback=explanation),
                       block("gap", prompt, answer=str(answer), feedback=correction),
                       block("card", question, answer=options[idx]), block("summary", summary)])
    validate(doc)
    return dict(content=doc, series=[series], ref=dict(status="revision", scope=label,
                topic="Ressource complémentaire. La série est un choix éditorial de MISSION, sans validation institutionnelle.",
                urls=[source]))


def collection():
    from content.tech_b import lessons as first
    from content.tech_gc import lessons as second
    return [*first, *second]


def manifest():
    result = {}
    for n, row in enumerate(collection(), 304):
        key = digest(row["content"])
        if key in result:
            raise ValueError("Cours en double")
        result[key] = dict(number=n, series=row["series"], ref=row["ref"])
    return result


if __name__ == "__main__":
    data = json.dumps(manifest(), ensure_ascii=False, indent=2) + "\n"
    Path(__file__).with_name("content").joinpath("technical.json").write_text(data, encoding="utf8")
    print(hashlib.sha256(data.encode()).hexdigest())
