"""Build the free MISSION collection and its per-version review manifest."""
from pathlib import Path
import hashlib
import json

from approvals import digest
from server import validate

ROOT = Path(__file__).resolve().parent


def block(name, text, **fields):
    return dict(id=name, type=name, schema=1, alt="", settings={"points": 1} if name == "choice" else {},
                data={"text": text, **fields})


def adapt(doc, item):
    # Replace the out-of-scope exercise. Do not grade the former off-program topic.
    return dict(doc, title=item["title"], skill=item["skill"], source=item["source"],
                blocks=[
                    block("situation", item["situation"]),
                    block("objective", item["skill"]),
                    block("choice", item["question"], options=item["options"],
                          answer=item["answer"], feedback=item["feedback"]),
                    block("guided", item["feedback"]),
                    block("card", item["question"], answer=item["options"][item["answer"]]),
                    block("summary", item["feedback"]),
                ])


def load(name):
    return json.loads((ROOT / name).read_text(encoding="utf8"))


def collection():
    source = load("mobile/assets/lessons.json")
    review = {r["title"]: r for r in load("content/review.json")}
    replacements = load("content/recentrage.json")
    if set(review) != {d["title"] for d in source} or len(source) != len(review):
        raise ValueError("Registre incomplet ou doublon.")
    if set(replacements) != {r["title"] for r in review.values() if r["decision"] == "hold"}:
        raise ValueError("Vérifier la liste des recentrages.")
    records = {}
    for n, doc in enumerate(source, 1):
        original = doc["title"]
        item = review[original]
        if original in replacements:
            correction = replacements[original]
            doc = adapt(doc, correction)
            item = dict(status="appui", reason=correction["reason"], urls=[correction["source"]])
        elif item["decision"] != "ready":
            raise ValueError(original)
        validate(doc)
        if item["status"] not in ("direct", "appui") or not item["urls"] or not all(
                u.startswith("https://dpfc-ci.net/") and "#page=" in u for u in item["urls"]):
            raise ValueError(original)
        ref = dict(status=item["status"], scope="Révision MISSION · " + doc["level"],
                   topic=item["reason"], urls=item["urls"])
        records[original] = (doc, dict(number=n, title=doc["title"], ref=ref))
    return records


def manifest():
    return {digest(doc): meta for doc, meta in collection().values()}


if __name__ == "__main__":
    output = ROOT / "content/release.json"
    output.write_text(json.dumps(manifest(), ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    print(hashlib.sha256(output.read_bytes()).hexdigest())
