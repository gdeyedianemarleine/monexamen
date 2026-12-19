"""Private learner profile and recent self-reported practice results."""

from datetime import datetime, timezone
import unicodedata

from accounts import AccountError, authenticate, initialize

SERIES = ("A", "A1", "A2", "B", "C", "D", "E", "F", "F1", "F2", "F3", "F4", "G1", "G2", "GC2")
KINDS = ("Exercices", "Devoirs", "Interrogations", "Jeux", "Examens blancs")
HISTORY_LIMIT = 200
FIELDS = {
    "get": {"action"},
    "set": {"action", "exam", "series"},
    "result": {"action", "kind", "subject", "score", "total"},
}

# Portable DDL, also applied by the PostgreSQL migration. Every result retains
# the exam and series at the time of the submission, even after a profile edit.
SCHEMA = (
    """CREATE TABLE IF NOT EXISTS study_profiles(
        learner TEXT PRIMARY KEY NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        exam TEXT NOT NULL,
        series TEXT NOT NULL,
        CHECK ((exam='BEPC' AND series='') OR (exam='BAC' AND series<>'')))""",
    """CREATE TABLE IF NOT EXISTS study_results(
        learner TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        seq BIGINT NOT NULL,
        exam TEXT NOT NULL,
        series TEXT NOT NULL,
        kind TEXT NOT NULL,
        subject TEXT NOT NULL,
        score INTEGER NOT NULL,
        total INTEGER NOT NULL,
        recorded TEXT NOT NULL,
        PRIMARY KEY(learner,seq),
        CHECK (total>0 AND score>=0 AND score<=total))""",
)


def _initialize(db):
    if getattr(db, "postgres", False):
        return
    initialize(db)
    for sql in SCHEMA:
        db.execute(sql)
    # Not all SQLite connections enable foreign keys.
    db.execute("""CREATE TRIGGER IF NOT EXISTS study_drop_learner
        AFTER DELETE ON learners BEGIN
            DELETE FROM study_results WHERE learner=OLD.id;
            DELETE FROM study_profiles WHERE learner=OLD.id;
        END""")


def erase(db, learner):
    """Remove the profile and its history inside the account deletion transaction."""
    _initialize(db)
    db.execute("DELETE FROM study_results WHERE learner=?", (learner,))
    db.execute("DELETE FROM study_profiles WHERE learner=?", (learner,))


def _validate(body):
    action = body.get("action") if isinstance(body, dict) else None
    if not isinstance(action, str) or body.keys() != FIELDS.get(action):
        raise AccountError(400, "Action ou champs du profil scolaire invalides.")
    if action == "set":
        exam, series = body["exam"], body["series"]
        if exam == "BEPC" and series != "":
            raise AccountError(422, "Le BEPC ne comporte pas de série.")
        if exam == "BAC" and series not in SERIES:
            raise AccountError(422, "Choisissez une série du BAC.")
        if exam not in ("BEPC", "BAC"):
            raise AccountError(422, "Choisissez le BEPC ou le BAC.")
    if action == "result":
        if body["kind"] not in KINDS:
            raise AccountError(422, "Activité inconnue.")
        subject = body["subject"]
        if (
            not isinstance(subject, str)
            or not subject.strip()
            or len(subject) > 120
            or any(
                unicodedata.category(c)[0] == "C" or c in "\u2028\u2029"
                for c in subject
            )
        ):
            raise AccountError(422, "Indiquez une matière de 1 à 120 caractères.")
        score, total = body["score"], body["total"]
        if not (
            type(score) is int
            and type(total) is int
            and 0 <= score <= total
            and 1 <= total <= 2**31 - 1
        ):
            raise AccountError(
                422, "Score entier attendu entre zéro et le total positif."
            )
    return action


def _result(db, user, exam, series, body):
    if not exam:
        raise AccountError(
            409, "Choisissez d’abord votre examen et votre série éventuelle."
        )
    # The write transaction serializes appends. Ordering does not depend on
    # client timestamps or on the precision of clocks across server instances.
    seq = db.execute(
        "SELECT COALESCE(MAX(seq),0)+1 FROM study_results WHERE learner=?", (user,)
    ).fetchone()[0]
    db.execute(
        """INSERT INTO study_results
           (learner,seq,exam,series,kind,subject,score,total,recorded)
           VALUES (?,?,?,?,?,?,?,?,?)""",
        (
            user,
            seq,
            exam,
            series,
            body["kind"],
            body["subject"].strip(),
            body["score"],
            body["total"],
            datetime.now(timezone.utc).isoformat(),
        ),
    )
    if seq > HISTORY_LIMIT:
        db.execute(
            "DELETE FROM study_results WHERE learner=? AND seq<=?",
            (user, seq - HISTORY_LIMIT),
        )


def handle(db, auth, body):
    """All operations require a live learner session and return its own snapshot."""
    action = _validate(body)
    _initialize(db)
    with db:
        db.execute("BEGIN" if action == "get" else "BEGIN IMMEDIATE")
        user = authenticate(db, {"action": "session"}, auth, "")["id"]
        if action == "set":
            db.execute(
                """INSERT INTO study_profiles (learner,exam,series) VALUES (?,?,?)
                   ON CONFLICT(learner) DO UPDATE SET
                   exam=excluded.exam,series=excluded.series""",
                (user, body["exam"], body["series"]),
            )
        profile = db.execute(
            "SELECT exam,series FROM study_profiles WHERE learner=?", (user,)
        ).fetchone()
        exam, series = profile if profile else ("", "")
        if action == "result":
            _result(db, user, exam, series, body)
        rows = db.execute(
            """SELECT kind,subject,score,total,recorded AS date,exam,series
               FROM study_results WHERE learner=? ORDER BY seq DESC LIMIT ?""",
            (user, HISTORY_LIMIT),
        )
        return {"exam": exam, "series": series, "results": [dict(row) for row in rows]}
