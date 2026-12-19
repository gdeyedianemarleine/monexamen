"""Private support requests. The HTTP layer resolves reviewer credentials."""

from datetime import datetime, timezone
import re
import secrets

from accounts import AccountError, authenticate, initialize

OPEN_LIMIT = 5
HISTORY_LIMIT = 50
PAGE_SIZE = 50
PUBLIC_FIELDS = "id, subject, message, status, reply, createdAt, updatedAt"


def _initialize(db):
    db.execute("""CREATE TABLE IF NOT EXISTS support_tickets(
        id TEXT PRIMARY KEY NOT NULL,
        learner TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        subject TEXT NOT NULL,
        message TEXT NOT NULL,
        status TEXT NOT NULL,
        reply TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL,
        CHECK ((status = 'open' AND reply = '') OR
               (status = 'closed' AND length(reply) > 0))
    )""")
    db.execute("""CREATE INDEX IF NOT EXISTS support_learner
        ON support_tickets(learner, updatedAt DESC, id)""")
    db.execute("""CREATE INDEX IF NOT EXISTS support_queue
        ON support_tickets(status DESC, createdAt, id)""")
    # Existing database connections do not always enable SQLite foreign keys.
    db.execute("""CREATE TRIGGER IF NOT EXISTS support_erase_on_learner_delete
        AFTER DELETE ON learners BEGIN
            DELETE FROM support_tickets WHERE learner = OLD.id;
        END""")


def _text(value, maximum, auth, *, single_line=False):
    if not isinstance(value, str) or len(value) > maximum:
        raise AccountError(422, f"Texte attendu, limité à {maximum} caractères.")
    value = value.replace("\r\n", "\n").strip()
    if (
        not value
        or re.search(r"[\x00-\x08\x0b-\x1f\x7f-\x9f\ud800-\udfff]", value)
        or (single_line and re.search(r"[\n\t\u2028\u2029]", value))
    ):
        raise AccountError(422, "Texte vide ou caractère interdit.")
    # Prevent accidental pasting of the current credential into a ticket.
    credential = auth.removeprefix("Bearer ")
    if (
        value == credential
        or (len(credential) >= 16 and credential in value)
        or re.search(r"(?i)\bbearer\s+\S+", value)
    ):
        raise AccountError(422, "Ne joignez pas de clé ni de jeton à un ticket.")
    return value


def _ticket(db, ticket_id):
    row = db.execute(
        f"SELECT {PUBLIC_FIELDS} FROM support_tickets WHERE id = ?", (ticket_id,)
    ).fetchone()
    if row is None:
        raise AccountError(404, "Ticket introuvable.")
    return dict(row)


def handle(db, auth, body, role=None):
    """Process one request with a fresh sqlite3.Row connection.

    Only the server's credential resolver may supply role. Never trust a role
    or learner ID provided by the client.
    """
    if not isinstance(body, dict):
        raise AccountError(400, "Objet attendu.")
    action = body.get("action")
    if action not in ("list", "create", "delete", "queue", "reply"):
        raise AccountError(400, "Action inconnue.")
    if action in ("queue", "reply"):
        if role != "reviewer":
            raise AccountError(403 if role else 401, "Accès relecteur requis.")
    elif role is not None:
        raise AccountError(403, "Session élève requise.")

    required = {
        "create": {"subject", "message"},
        "delete": {"id"},
        "reply": {"id", "reply"},
    }.get(action, set())
    if action == "queue" and "offset" in body:
        required.add("offset")
    if body.keys() != {"action"} | required:
        raise AccountError(400, "Champs du ticket invalides.")

    offset = body.get("offset", 0)
    if type(offset) is not int or not 0 <= offset <= 2**31 - 1:
        raise AccountError(422, "Position de page invalide.")
    ticket_id = body.get("id")
    if action in ("delete", "reply") and (
        not isinstance(ticket_id, str) or not re.fullmatch("[0-9a-f]{32}", ticket_id)
    ):
        raise AccountError(422, "Identifiant de ticket invalide.")

    with db:
        # Serialize session validation, limits and mutations. In particular a
        # second reviewer must never silently overwrite an answer.
        if action not in ("queue", "list"):
            db.execute("BEGIN IMMEDIATE")
        if role is None:
            learner = authenticate(db, {"action": "session"}, auth, "")["id"]
        else:
            initialize(db)
        _initialize(db)

        if action == "list":
            rows = db.execute(
                f"""SELECT {PUBLIC_FIELDS} FROM support_tickets
                    WHERE learner = ? ORDER BY updatedAt DESC, id LIMIT ?""",
                (learner, HISTORY_LIMIT),
            )
            return {"tickets": [dict(row) for row in rows], "more": False}
        if action == "queue":
            rows = db.execute(
                f"""SELECT {PUBLIC_FIELDS} FROM support_tickets
                    ORDER BY status DESC, createdAt, id LIMIT ? OFFSET ?""",
                (PAGE_SIZE + 1, offset),
            ).fetchall()
            return {
                "tickets": [dict(row) for row in rows[:PAGE_SIZE]],
                "more": len(rows) > PAGE_SIZE,
            }

        if action == "delete":
            deleted = db.execute(
                "DELETE FROM support_tickets WHERE id = ? AND learner = ?",
                (ticket_id, learner),
            ).rowcount
            if not deleted:
                raise AccountError(404, "Ticket introuvable.")
            return {"deleted": True}

        now = datetime.now(timezone.utc).isoformat(timespec="microseconds")
        if action == "reply":
            reply = _text(body["reply"], 2000, auth)
            changed = db.execute(
                """UPDATE support_tickets SET status='closed', reply=?, updatedAt=?
                   WHERE id=? AND status='open'""",
                (reply, now, ticket_id),
            ).rowcount
            ticket = _ticket(db, ticket_id)
            if not changed:
                raise AccountError(409, "Ce ticket a déjà reçu une réponse.")
            return {"ticket": ticket}

        subject = _text(body["subject"], 100, auth, single_line=True)
        message = _text(body["message"], 2000, auth)
        count, opened = db.execute(
            """SELECT count(*), count(CASE WHEN status='open' THEN 1 END)
               FROM support_tickets WHERE learner = ?""",
            (learner,),
        ).fetchone()
        if count >= HISTORY_LIMIT:
            raise AccountError(409, "Historique plein. Supprimez un ancien ticket.")
        if opened >= OPEN_LIMIT:
            raise AccountError(409, "Cinq tickets sont déjà ouverts.")
        ticket_id = secrets.token_hex(16)
        db.execute(
            """INSERT INTO support_tickets
               (id, learner, subject, message, status, reply, createdAt, updatedAt)
               VALUES (?, ?, ?, ?, 'open', '', ?, ?)""",
            (ticket_id, learner, subject, message, now, now),
        )
        return {"ticket": _ticket(db, ticket_id)}
