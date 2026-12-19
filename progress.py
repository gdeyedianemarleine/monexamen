"""One private, replaceable learning snapshot per account. Not an official grade."""
from datetime import datetime
import json
import re

from accounts import AccountError, authenticate


def require(ok):
    if not ok:
        raise AccountError(422, "Format de sauvegarde incorrect.")


def fields(obj, names):
    require(type(obj) is dict and obj.keys() == set(names.split()))


def number(value, maximum=2**31 - 1):
    require(type(value) is int and 0 <= value <= maximum)


def text(value):
    require(type(value) is str and len(value) <= 8192)


def date(value):
    text(value)
    try:
        datetime.fromisoformat(value)
    except ValueError:
        require(False)


def sequence(values):
    require(type(values) is list)
    return values


def indices(values, maximum):
    for v in sequence(values):
        number(v, maximum)


def course(key):
    text(key)
    try:
        parts = json.loads(key)
    except (ValueError, RecursionError):
        require(False)
    require(type(parts) is list and len(parts) == 4)
    require(parts[0] in ("BEPC", "BAC") and type(parts[3]) is int and parts[3] == 1)
    text(parts[1])
    text(parts[2])


def validate(data):
    # A tombstone retains only the revision to reject delayed uploads.
    if data == {}:
        return
    fields(data, "schema diagnostic quizzes results attempts exams pages")
    require(type(data["schema"]) is int and data["schema"] == 1)
    indices(data["diagnostic"], 1)
    require(len(data["diagnostic"]) <= 3)
    require(type(data["quizzes"]) is dict and type(data["pages"]) is dict)
    for k, v in data["pages"].items():
        text(k)
        require(k.startswith("page:"))
        course(k[5:])
        text(v)
        require(re.fullmatch(r"[A-Za-z0-9_-]{1,64}", v))
    for k, v in data["quizzes"].items():
        course(k)
        indices(v, 100)
        require(len(v) <= 100)
    for result in sequence(data["results"]):
        fields(result, "title subject exam points max date")
        for key in ("title", "subject", "exam"):
            text(result[key])
        number(result["max"])
        require(result["max"] > 0 and result["exam"] in ("BEPC", "BAC"))
        number(result["points"], result["max"])
        date(result["date"])
    for attempt in sequence(data["attempts"]):
        fields(attempt, "item seconds correct help date picks")
        number(attempt["seconds"])
        date(attempt["date"])
        require(type(attempt["correct"]) is bool and type(attempt["help"]) is bool)
        item = attempt["item"]
        fields(item, "subject topic level text exam minutes options steps answers")
        for key in ("subject", "topic", "level", "text", "exam"):
            text(item[key])
        number(item["minutes"])
        for key in ("options", "steps"):
            for v in sequence(item[key]):
                text(v)
        require(2 <= len(item["options"]) <= 6 and len(item["steps"]) == 3)
        require(item["answers"] and attempt["picks"])
        for values in (item["answers"], attempt["picks"]):
            indices(values, len(item["options"]) - 1)
        require(attempt["correct"] == (set(item["answers"]) == set(attempt["picks"])))
    for exam in sequence(data["exams"]):
        fields(exam, "label answers expected seconds")
        text(exam["label"])
        number(exam["seconds"])
        require(len(sequence(exam["answers"])) == len(sequence(exam["expected"])) == 2)
        for v in exam["answers"]:
            text(v)
            require(re.fullmatch(r"-?[0-9]{1,16}", v))
        indices(exam["expected"], 2**31 - 1)


def sync(db, auth, body):
    if body is not None:
        db.execute("BEGIN IMMEDIATE")
    user = authenticate(db, {"action": "session"}, auth, "")["id"]
    db.execute("""CREATE TABLE IF NOT EXISTS progress(
        learner TEXT PRIMARY KEY, version INTEGER NOT NULL, data TEXT NOT NULL)""")
    row = db.execute("SELECT version,data FROM progress WHERE learner=?", (user,)).fetchone()
    version = row[0] if row else 0
    if body is None:
        return {"version": version, "data": json.loads(row[1]) if row else {}}
    fields(body, "version data")
    number(body["version"])
    if body["version"] != version:
        raise AccountError(409, "Sauvegarde modifiée sur un autre appareil. Actualisez.")
    data = body["data"]
    validate(data)
    encoded = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    try:
        require(len(encoded.encode()) <= 256 * 1024)
    except UnicodeError:
        require(False)
    db.execute("""INSERT INTO progress VALUES (?,?,?)
        ON CONFLICT(learner) DO UPDATE SET version=excluded.version,data=excluded.data""",
        (user, version + 1, encoded))
    return {"version": version + 1, "data": data}
