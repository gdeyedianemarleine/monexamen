"""Voluntary, revocable family and classroom sharing of aggregate counters."""

import re
import secrets
import time
import unicodedata

import accounts
from accounts import AccountError

CODE_TTL = 600
PAGE = 50
AUDIT_TTL = 90 * 86400
ADMIN = ("admin", "adminDelete", "adminRevoke")
FIELDS = {
    "summary": "",
    "parentCode": "",
    "cancelParentCode": "",
    "linkParent": "code",
    "unlink": "id",
    "createClass": "school name",
    "classCode": "id kind",
    "cancelClassCode": "id kind",
    "joinClass": "code",
    "removeMember": "id",
    "deleteClass": "id",
    "admin": "",
    "adminDelete": "id",
    "adminRevoke": "id",
}

# Also used by PostgreSQL bootstrap. Only opaque references go into the journal.
SCHEMA = (
    """CREATE TABLE IF NOT EXISTS community_links(
        id TEXT PRIMARY KEY NOT NULL,
        child TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        guardian TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        CHECK(child <> guardian), UNIQUE(child, guardian))""",
    "CREATE INDEX IF NOT EXISTS community_guardian ON community_links(guardian)",
    """CREATE TABLE IF NOT EXISTS community_classes(
        id TEXT PRIMARY KEY NOT NULL,
        owner TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        school TEXT NOT NULL, name TEXT NOT NULL, UNIQUE(owner,school,name))""",
    """CREATE TABLE IF NOT EXISTS community_members(
        id TEXT PRIMARY KEY NOT NULL,
        class_id TEXT NOT NULL REFERENCES community_classes(id) ON DELETE CASCADE,
        learner TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        role TEXT NOT NULL CHECK(role IN ('owner','student','teacher')),
        UNIQUE(class_id,learner))""",
    "CREATE INDEX IF NOT EXISTS community_learner ON community_members(learner)",
    """CREATE TABLE IF NOT EXISTS community_invites(
        digest TEXT PRIMARY KEY NOT NULL,
        issuer TEXT NOT NULL REFERENCES learners(id) ON DELETE CASCADE,
        class_id TEXT REFERENCES community_classes(id) ON DELETE CASCADE,
        kind TEXT NOT NULL CHECK(kind IN ('parent','teacher','student')),
        expires BIGINT NOT NULL,
        CHECK((kind='parent') = (class_id IS NULL)))""",
    "CREATE INDEX IF NOT EXISTS community_issuer ON community_invites(issuer)",
    "CREATE INDEX IF NOT EXISTS community_expiry ON community_invites(expires)",
    """CREATE TABLE IF NOT EXISTS community_audit(
        id TEXT PRIMARY KEY NOT NULL, at BIGINT NOT NULL,
        action TEXT NOT NULL, target TEXT NOT NULL)""",
    "CREATE INDEX IF NOT EXISTS community_recent ON community_audit(at DESC,id DESC)",
)


WORK_SCHEMA = (
    """CREATE TABLE IF NOT EXISTS community_tasks(
        id TEXT PRIMARY KEY NOT NULL,
        class_id TEXT NOT NULL REFERENCES community_classes(id) ON DELETE CASCADE,
        author TEXT NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
        category TEXT NOT NULL, title TEXT NOT NULL, prompt TEXT NOT NULL,
        created BIGINT NOT NULL, due BIGINT NOT NULL, closed INTEGER NOT NULL DEFAULT 0,
        UNIQUE(class_id,title))""",
    """CREATE TABLE IF NOT EXISTS community_papers(
        id TEXT PRIMARY KEY NOT NULL,
        task TEXT NOT NULL REFERENCES community_tasks(id) ON DELETE CASCADE,
        student TEXT NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
        answer TEXT NOT NULL, submitted BIGINT NOT NULL, UNIQUE(task,student))""",
    """CREATE TABLE IF NOT EXISTS community_feedback(
        paper TEXT PRIMARY KEY NOT NULL REFERENCES community_papers(id) ON DELETE CASCADE,
        assessor TEXT NOT NULL REFERENCES community_members(id) ON DELETE CASCADE,
        score INTEGER NOT NULL CHECK(score BETWEEN 0 AND 20),
        note TEXT NOT NULL, graded BIGINT NOT NULL)""",
    """CREATE TABLE IF NOT EXISTS community_goals(
        link TEXT PRIMARY KEY NOT NULL REFERENCES community_links(id) ON DELETE CASCADE,
        target INTEGER NOT NULL, state TEXT NOT NULL)""",
)

_SQLITE_CLEANUP = (
    """CREATE TRIGGER IF NOT EXISTS community_drop_task AFTER DELETE ON community_tasks
       BEGIN DELETE FROM community_papers WHERE task=OLD.id; END""",
    """CREATE TRIGGER IF NOT EXISTS community_drop_paper AFTER DELETE ON community_papers
       BEGIN DELETE FROM community_feedback WHERE paper=OLD.id; END""",
    """CREATE TRIGGER IF NOT EXISTS community_drop_member AFTER DELETE ON community_members
       BEGIN
         DELETE FROM community_tasks WHERE author=OLD.id;
         DELETE FROM community_papers WHERE student=OLD.id;
         DELETE FROM community_feedback WHERE assessor=OLD.id;
       END""",
    """CREATE TRIGGER IF NOT EXISTS community_drop_link AFTER DELETE ON community_links
       BEGIN DELETE FROM community_goals WHERE link=OLD.id; END""",
)

_WORK = {
    "work": "id",
    "taskView": "id",
    "publishTask": "id category title prompt due",
    "submitPaper": "id answer",
    "gradePaper": "id score note",
    "closeTask": "id",
    "deleteTask": "id",
}
FIELDS.update(_WORK)
FIELDS.update(
    {
        "renameClass": "id school name",
        "proposeGoal": "id target",
        "answerGoal": "id accept",
        "removeGoal": "id",
    }
)


def _initialize(db):
    for sql in SCHEMA + WORK_SCHEMA + _SQLITE_CLEANUP:
        db.execute(sql)
    db.execute("""CREATE TABLE IF NOT EXISTS progress(
        learner TEXT PRIMARY KEY, version INTEGER NOT NULL, data TEXT NOT NULL)""")
    # SQLite may have foreign keys disabled on account deletion connections.
    db.execute("""CREATE TRIGGER IF NOT EXISTS community_drop_class
        AFTER DELETE ON community_classes BEGIN
            DELETE FROM community_invites WHERE class_id=OLD.id;
            DELETE FROM community_members WHERE class_id=OLD.id;
        END""")
    db.execute("""CREATE TRIGGER IF NOT EXISTS community_drop_learner
        AFTER DELETE ON learners BEGIN
            DELETE FROM community_invites WHERE issuer=OLD.id;
            DELETE FROM community_members WHERE learner=OLD.id;
            DELETE FROM community_links WHERE child=OLD.id OR guardian=OLD.id;
            DELETE FROM community_classes WHERE owner=OLD.id;
        END""")


def erase(db, learner_id):
    """Erase all associations within the caller's transaction; no report copies."""
    accounts.initialize(db)
    _initialize(db)
    db.execute("DELETE FROM community_invites WHERE issuer=?", (learner_id,))
    db.execute("DELETE FROM community_members WHERE learner=?", (learner_id,))
    db.execute(
        "DELETE FROM community_links WHERE child=? OR guardian=?",
        (learner_id, learner_id),
    )
    db.execute("DELETE FROM community_classes WHERE owner=?", (learner_id,))


def _check(ok, status=404, message="Référence introuvable."):
    if not ok:
        raise AccountError(status, message)


def _count(db, sql, *args):
    return db.execute(sql, args).fetchone()[0]


def _limit(db, maximum, sql, *args):
    _check(_count(db, sql, *args) < maximum, 409, "Limite de capacité atteinte.")


def _label(value, auth):
    _check(isinstance(value, str), 422, "Libellé attendu.")
    label = value.strip()
    _check(
        1 <= len(label) <= 80
        and not any(
            unicodedata.category(c)[0] == "C" or c in "\u2028\u2029" for c in label
        )
        and auth.removeprefix("Bearer ") not in label,
        422,
        "Libellé de 1 à 80 caractères sur une seule ligne.",
    )
    return label


def _validate(body, role):
    _check(isinstance(body, dict), 400, "Objet attendu.")
    action = body.get("action")
    _check(isinstance(action, str) and action in FIELDS, 400, "Action inconnue.")
    if action in ADMIN:
        _check(role == "reviewer", 403 if role else 401, "Accès administratif requis.")
    else:
        _check(role is None, 403, "Session personnelle requise.")
    expected = {"action", *FIELDS[action].split()}
    if action == "admin" and "offset" in body:
        expected.add("offset")
        pos = body["offset"]
        _check(type(pos) is int and 0 <= pos <= 2**31 - 1, 422, "Position invalide.")
    _check(body.keys() == expected, 400, "Champs inattendus ou absents.")
    for key, pattern in (("id", "[a-f0-9]{32}"), ("code", "[A-Za-z0-9_-]{16}")):
        if key in body:
            value = body[key]
            _check(
                isinstance(value, str) and re.fullmatch(pattern, value),
                422,
                "Code ou référence invalide.",
            )
    if "kind" in body:
        _check(body["kind"] in ("student", "teacher"), 422, "Rôle de classe invalide.")
    return action


def _reports(db, learner):
    # Compute only counts in the database. Never retrieve answers, dates, free
    # text or the progress of classmates through the community endpoint.
    if getattr(db, "postgres", False):
        counters = """
            json_array_length(data::json->'attempts'),
            (SELECT count(*) FROM json_array_elements(data::json->'attempts') a
                WHERE a->>'correct' = 'true'),
            json_array_length(data::json->'results'),
            json_array_length(data::json->'exams')"""
    else:
        counters = """
            json_array_length(data,'$.attempts'),
            (SELECT count(*) FROM json_each(data,'$.attempts') a
                WHERE json_extract(a.value,'$.correct')=1),
            json_array_length(data,'$.results'),
            json_array_length(data,'$.exams')"""
    rows = db.execute(
        f"""SELECT learner,{counters} FROM progress WHERE learner IN (
            SELECT child FROM community_links WHERE guardian=?
            UNION
            SELECT s.learner FROM community_members s
                JOIN community_members me ON me.class_id=s.class_id
            WHERE me.learner=? AND me.role IN ('teacher','owner') AND s.role='student'
        )""",
        (learner, learner),
    )
    return {
        user: (attempts or 0, correct, results or 0, exams or 0)
        for user, attempts, correct, results, exams in rows
    }


def _summary(db, user):
    reports = _reports(db, user)

    def report(uid):
        attempts, correct, results, exams = reports.get(uid, (0, 0, 0, 0))
        return dict(attempts=attempts, correct=correct, results=results, exams=exams)

    parents = [
        dict(id=link, alias=alias)
        for link, alias in db.execute(
            """SELECT f.id,l.alias FROM community_links f JOIN learners l ON l.id=f.guardian
               WHERE f.child=? ORDER BY l.alias""",
            (user,),
        )
    ]
    children = [
        dict(id=link, alias=alias, report=report(uid))
        for link, alias, uid in db.execute(
            """SELECT f.id,l.alias,l.id FROM community_links f JOIN learners l ON l.id=f.child
               WHERE f.guardian=? ORDER BY l.alias""",
            (user,),
        )
    ]
    classes = {}
    rows = db.execute(
        """SELECT c.id,c.school,c.name,me.role,m.id,l.alias,m.role,m.learner
           FROM community_members me JOIN community_classes c ON c.id=me.class_id
           JOIN community_members m ON m.class_id=c.id
           JOIN learners l ON l.id=m.learner
           WHERE me.learner=? AND (me.role IN ('teacher','owner') OR me.id=m.id)
           ORDER BY c.school,c.name,c.id,m.role,l.alias""",
        (user,),
    )
    for cid, school, name, viewer, mid, alias, role, uid in rows:
        group = classes.setdefault(
            cid, dict(id=cid, school=school, name=name, role=viewer, members=[])
        )
        member = dict(id=mid, alias=alias, role=role)
        if role == "student" and viewer != "student":
            member["report"] = report(uid)
        group["members"].append(member)
    goals = [
        dict(r)
        for r in db.execute(
            """SELECT g.link,g.target,g.state FROM community_goals g
        JOIN community_links l ON l.id=g.link WHERE l.guardian=? OR l.child=?""",
            (user, user),
        )
    ]
    return dict(
        parents=parents, children=children, classes=list(classes.values()), goals=goals
    )


def _admin(db, now, offset):
    counts = db.execute(
        """SELECT (SELECT count(*) FROM learners),
                  (SELECT count(*) FROM sessions WHERE expires>?),
                  (SELECT count(*) FROM community_links),
                  (SELECT count(*) FROM community_classes)""",
        (now,),
    ).fetchone()
    classes = db.execute(
        """SELECT c.id,c.school,c.name,
              count(CASE WHEN m.role='student' THEN 1 END) AS students,
              count(CASE WHEN m.role='teacher' THEN 1 END) AS teachers
           FROM community_classes c JOIN community_members m ON c.id=m.class_id
           GROUP BY c.id,c.school,c.name ORDER BY c.school,c.name,c.id LIMIT ? OFFSET ?""",
        (PAGE, offset),
    )
    families = db.execute(
        "SELECT id FROM community_links ORDER BY id LIMIT ? OFFSET ?", (PAGE, offset)
    )
    audit = db.execute(
        """SELECT action,at,target FROM community_audit WHERE at>=?
           ORDER BY at DESC,id DESC LIMIT 100""",
        (now - AUDIT_TTL,),
    )
    return dict(
        teaching=dict(
            db.execute(
                """SELECT
            (SELECT count(*) FROM community_tasks) AS tasks,
            (SELECT count(*) FROM community_papers) AS papers,
            (SELECT count(*) FROM community_feedback) AS grades,
            (SELECT count(*) FROM community_members WHERE role='teacher') AS teachers,
            (SELECT count(*) FROM community_members WHERE role='student') AS students,
            (SELECT count(*) FROM community_members WHERE role='owner') AS owners,
            (SELECT count(*) FROM community_invites WHERE expires>?) AS invitations""",
                (now,),
            ).fetchone()
        ),
        accounts=counts[0],
        sessions=counts[1],
        links=counts[2],
        classCount=counts[3],
        classes=[dict(row) for row in classes],
        families=[dict(row) for row in families],
        more=offset + PAGE < max(counts[2], counts[3]),
        audit=[dict(row) for row in audit],
    )


def _invite(db, user, body, now):
    cid = body.get("id")
    kind = body.get("kind", "parent")
    if cid:
        _check(
            db.execute(
                "SELECT 1 FROM community_classes WHERE id=? AND owner=?", (cid, user)
            ).fetchone()
        )
        db.execute(
            "DELETE FROM community_invites WHERE class_id=? AND kind=?", (cid, kind)
        )
    else:
        db.execute(
            "DELETE FROM community_invites WHERE issuer=? AND kind='parent'", (user,)
        )
    if body["action"].startswith("cancel"):
        return {}
    code = kind[0].upper() + secrets.token_urlsafe(12)[:15]
    expires = now + CODE_TTL
    db.execute(
        "INSERT INTO community_invites VALUES (?,?,?,?,?)",
        (accounts.digest(code).hex(), user, cid, kind, expires),
    )
    return dict(code=code, expires=expires)


def _join(db, user, action, code, now):
    digest = accounts.digest(code).hex()
    row = db.execute(
        "SELECT issuer,class_id,kind FROM community_invites WHERE digest=? AND expires>?",
        (digest, now),
    ).fetchone()
    _check(
        row and (row["kind"] == "parent") == (action == "linkParent"),
        404,
        "Code introuvable ou expiré.",
    )
    issuer, cid, kind = row
    _check(issuer != user, 409, "Vous ne pouvez pas utiliser votre propre code.")
    target = secrets.token_hex(16)
    if kind == "parent":
        _limit(db, 3, "SELECT count(*) FROM community_links WHERE child=?", issuer)
        _limit(db, 8, "SELECT count(*) FROM community_links WHERE guardian=?", user)
        _check(
            not db.execute(
                "SELECT 1 FROM community_links WHERE child=? AND guardian=?",
                (issuer, user),
            ).fetchone(),
            409,
            "Lien déjà actif.",
        )
        db.execute("INSERT INTO community_links VALUES (?,?,?)", (target, issuer, user))
    else:
        _limit(db, 15, "SELECT count(*) FROM community_members WHERE learner=?", user)
        _limit(
            db,
            5 if kind == "teacher" else 60,
            "SELECT count(*) FROM community_members WHERE class_id=? AND role=?",
            cid,
            kind,
        )
        _check(
            not db.execute(
                "SELECT 1 FROM community_members WHERE class_id=? AND learner=?",
                (cid, user),
            ).fetchone(),
            409,
            "Membre déjà inscrit.",
        )
        db.execute(
            "INSERT INTO community_members VALUES (?,?,?,?)", (target, cid, user, kind)
        )
    db.execute("DELETE FROM community_invites WHERE digest=?", (digest,))
    return target


def _create(db, user, body, auth):
    school, name = (_label(body[k], auth) for k in ("school", "name"))
    _limit(db, 5, "SELECT count(*) FROM community_classes WHERE owner=?", user)
    _limit(db, 15, "SELECT count(*) FROM community_members WHERE learner=?", user)
    _check(
        not db.execute(
            "SELECT 1 FROM community_classes WHERE owner=? AND school=? AND name=?",
            (user, school, name),
        ).fetchone(),
        409,
        "Classe déjà créée.",
    )
    cid = secrets.token_hex(16)
    db.execute(
        "INSERT INTO community_classes VALUES (?,?,?,?)", (cid, user, school, name)
    )
    db.execute(
        "INSERT INTO community_members VALUES (?,?,?,'owner')",
        (secrets.token_hex(16), cid, user),
    )
    return cid


def _content(raw, auth):
    _check(isinstance(raw, str), 422, "Texte requis.")
    text = raw.replace("\r\n", "\n").strip()
    _check(
        0 < len(text) <= 1500
        and auth.removeprefix("Bearer ") not in text
        and all(ch == "\n" or unicodedata.category(ch)[0] != "C" for ch in text),
        422,
        "Saisissez un texte de 1 à 1 500 caractères.",
    )
    return text


def _task_rows(db, cid, member, teaching, selected):
    # No other learner's answer, identity or score is returned to students.
    scope = "" if teaching else " AND p.student=?"
    params = (cid,) if teaching else (member, cid)
    rows = db.execute(
        """SELECT t.id,t.category,t.title,t.created,t.due,t.closed,t.author,
            count(p.id) AS submitted,count(f.paper) AS graded
            FROM community_tasks t
            LEFT JOIN community_papers p ON p.task=t.id"""
        + scope
        + """
            LEFT JOIN community_feedback f ON f.paper=p.id
            WHERE t.class_id=? GROUP BY t.id,t.category,t.title,t.created,t.due,t.closed,t.author
            ORDER BY t.created DESC,t.id""",
        params,
    )
    tasks = []
    for row in rows:
        task = dict(row)
        task["mine"] = task.pop("author") == member
        tasks.append(task)
    view = {"tasks": tasks}
    if selected:
        prompt = db.execute(
            "SELECT prompt FROM community_tasks WHERE id=? AND class_id=?",
            (selected, cid),
        ).fetchone()
        _check(prompt)
        papers = db.execute(
            """SELECT p.id,l.alias,p.answer,p.submitted,f.score,f.note,f.graded
               FROM community_papers p
               JOIN community_members m ON m.id=p.student
               JOIN learners l ON l.id=m.learner
               LEFT JOIN community_feedback f ON f.paper=p.id
               WHERE p.task=?""" + scope + " ORDER BY p.submitted,p.id",
            (selected,) if teaching else (selected, member),
        )
        view.update(
            selected=selected, prompt=prompt[0], papers=[dict(p) for p in papers]
        )
    return view


def _classwork(db, user, auth, body, now):
    action, ref = body["action"], body["id"]
    selected = None
    cid = ref
    if action not in ("work", "publishTask"):
        if action == "gradePaper":
            paper = db.execute(
                "SELECT task FROM community_papers WHERE id=?", (ref,)
            ).fetchone()
            _check(paper)
            selected = paper[0]
        else:
            selected = ref
        task = db.execute(
            "SELECT class_id,author,category,due,closed FROM community_tasks WHERE id=?",
            (selected,),
        ).fetchone()
        _check(task)
        cid = task[0]
    row = db.execute(
        "SELECT id,role FROM community_members WHERE class_id=? AND learner=?",
        (cid, user),
    ).fetchone()
    _check(row)
    member, role = row
    teaching = role in ("owner", "teacher")
    if action == "publishTask":
        _check(teaching, 403, "Réservé à l’équipe pédagogique de cette classe.")
        _limit(db, 60, "SELECT count(*) FROM community_tasks WHERE class_id=?", cid)
        title = _label(body["title"], auth)
        _check(
            not db.execute(
                "SELECT 1 FROM community_tasks WHERE class_id=? AND title=?",
                (cid, title),
            ).fetchone(),
            409,
            "Ce titre existe déjà dans cette classe.",
        )
        category = body["category"]
        due = body["due"]
        _check(
            category in ("lesson", "exercise", "exam", "resource"),
            422,
            "Type d’activité invalide.",
        )
        _check(
            type(due) is int
            and (
                due == 0
                or (category in ("exercise", "exam") and now < due <= now + 366 * 86400)
            ),
            422,
            "Choisissez une échéance future dans les 366 jours.",
        )
        ref = selected = secrets.token_hex(16)
        db.execute(
            """INSERT INTO community_tasks(id,class_id,author,category,title,prompt,created,due)
            VALUES(?,?,?,?,?,?,?,?)""",
            (
                ref,
                cid,
                member,
                category,
                title,
                _content(body["prompt"], auth),
                now,
                due,
            ),
        )
    elif action == "submitPaper":
        _check(role == "student", 403, "Réservé aux élèves inscrits.")
        _check(
            task[2] in ("exercise", "exam")
            and not task[4]
            and (not task[3] or now < task[3]),
            409,
            "Cette activité ne reçoit plus de copies.",
        )
        _check(
            not db.execute(
                "SELECT 1 FROM community_papers WHERE task=? AND student=?",
                (selected, member),
            ).fetchone(),
            409,
            "Copie déjà remise.",
        )
        ref = secrets.token_hex(16)
        db.execute(
            "INSERT INTO community_papers VALUES(?,?,?,?,?)",
            (ref, selected, member, _content(body["answer"], auth), now),
        )
    elif action == "gradePaper":
        _check(teaching, 403, "Correction réservée à l’équipe de cette classe.")
        score = body["score"]
        _check(
            type(score) is int and 0 <= score <= 20,
            422,
            "Note entière de 0 à 20 attendue.",
        )
        _check(
            not db.execute(
                "SELECT 1 FROM community_feedback WHERE paper=?", (ref,)
            ).fetchone(),
            409,
            "Cette copie a déjà été corrigée.",
        )
        db.execute(
            "INSERT INTO community_feedback VALUES(?,?,?,?,?)",
            (ref, member, score, _content(body["note"], auth), now),
        )
    elif action in ("closeTask", "deleteTask"):
        _check(
            role == "owner" or member == task[1],
            403,
            "Réservé au responsable ou à l’auteur.",
        )
        if action == "deleteTask":
            db.execute("DELETE FROM community_tasks WHERE id=?", (selected,))
            selected = None
        else:
            _check(
                task[2] in ("exercise", "exam") and not task[4],
                409,
                "Clôture impossible.",
            )
            db.execute("UPDATE community_tasks SET closed=1 WHERE id=?", (selected,))
    return ref, _task_rows(db, cid, member, teaching, selected)


def _goal(db, user, body):
    ref = body["id"]
    link = db.execute(
        """SELECT child,guardian FROM community_links
         WHERE id=? AND (child=? OR guardian=?)""",
        (ref, user, user),
    ).fetchone()
    _check(link)
    if body["action"] == "proposeGoal":
        _check(link[1] == user, 403, "Proposition réservée au parent associé.")
        target = body["target"]
        _check(
            type(target) is int and 1 <= target <= 100,
            422,
            "Objectif de 1 à 100 tentatives.",
        )
        _check(
            not db.execute(
                "SELECT 1 FROM community_goals WHERE link=?", (ref,)
            ).fetchone(),
            409,
            "Un objectif est déjà associé à ce lien.",
        )
        db.execute("INSERT INTO community_goals VALUES(?,?,'pending')", (ref, target))
    elif body["action"] == "answerGoal":
        _check(link[0] == user, 403, "Réponse réservée à l’élève.")
        _check(type(body["accept"]) is bool, 422, "Réponse attendue.")
        state = "accepted" if body["accept"] else "declined"
        _check(
            db.execute(
                """UPDATE community_goals SET state=?
            WHERE link=? AND state='pending'""",
                (state, ref),
            ).rowcount,
            409,
            "Proposition indisponible.",
        )
    else:
        _check(db.execute("DELETE FROM community_goals WHERE link=?", (ref,)).rowcount)


def _rename(db, user, auth, body):
    cid = body["id"]
    school, name = (_label(body[k], auth) for k in ("school", "name"))
    _check(
        not db.execute(
            """SELECT id FROM community_classes WHERE owner=? AND school=? AND name=?
        AND id<>?""",
            (user, school, name, cid),
        ).fetchone(),
        409,
        "Cette classe existe déjà.",
    )
    _check(
        db.execute(
            """UPDATE community_classes SET school=?,name=? WHERE owner=? AND id=?""",
            (school, name, user, cid),
        ).rowcount
    )


def handle(db, auth, body, role=None):
    """Role is supplied only by the HTTP authorization layer."""
    action = _validate(body, role)
    # Initialize SQLite outside a deferred read transaction, so two first-time
    # readers cannot deadlock each other when upgrading to create the schema.
    if not getattr(db, "postgres", False):
        accounts.initialize(db)
        _initialize(db)
    with db:
        db.execute(
            "BEGIN"
            if action in ("summary", "admin", "work", "taskView")
            else "BEGIN IMMEDIATE"
        )
        if role is None:
            user = accounts.authenticate(db, {"action": "session"}, auth, "")["id"]
        else:
            user = None
        now = int(time.time())
        if action == "admin":
            return _admin(db, now, body.get("offset", 0))
        if action == "summary":
            return _summary(db, user)
        if action in ("work", "taskView"):
            return _classwork(db, user, auth, body, now)[1]
        db.execute("DELETE FROM community_invites WHERE expires<=?", (now,))
        extra = {}
        target = body.get("id", "")
        if action in _WORK:
            target, extra = _classwork(db, user, auth, body, now)
        elif action in ("proposeGoal", "answerGoal", "removeGoal"):
            _goal(db, user, body)
        elif action == "renameClass":
            _rename(db, user, auth, body)
        elif action in (
            "parentCode",
            "cancelParentCode",
            "classCode",
            "cancelClassCode",
        ):
            extra = _invite(db, user, body, now)
        elif action in ("linkParent", "joinClass"):
            target = _join(db, user, action, body["code"], now)
        elif action == "createClass":
            target = _create(db, user, body, auth)
        elif action == "removeMember":
            _check(
                db.execute(
                    """DELETE FROM community_members WHERE id=? AND role<>'owner' AND
                   (learner=? OR class_id IN (SELECT id FROM community_classes WHERE owner=?))""",
                    (target, user, user),
                ).rowcount
            )
        elif action in ("unlink", "adminRevoke"):
            _check(
                db.execute(
                    """DELETE FROM community_links WHERE id=?
                   AND (child=? OR guardian=? OR ?=1)""",
                    (target, user, user, int(action == "adminRevoke")),
                ).rowcount
            )
        elif action in ("deleteClass", "adminDelete"):
            _check(
                db.execute(
                    "DELETE FROM community_classes WHERE id=? AND (owner=? OR ?=1)",
                    (target, user, int(action == "adminDelete")),
                ).rowcount
            )

        if action in ("parentCode", "cancelParentCode"):
            target = "Invitation familiale"
        db.execute(
            "INSERT INTO community_audit VALUES (?,?,?,?)",
            (f"{time.time_ns():020d}-{secrets.token_hex(6)}", now, action, target),
        )
        db.execute("DELETE FROM community_audit WHERE at<?", (now - AUDIT_TTL,))
        if action in ADMIN:
            return _admin(db, now, 0)
        if action in _WORK:
            return extra
        return {**_summary(db, user), **extra}
