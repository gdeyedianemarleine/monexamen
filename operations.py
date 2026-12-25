"""Authenticated operational reports. Never return credentials or learner answers."""
import json
import os
import re
import secrets
import time
import accounts
import billing
import community_api
import support_api
import study_api
from accounts import AccountError

SCHEMA = (
    """CREATE TABLE IF NOT EXISTS mission_policy(
        revision BIGINT PRIMARY KEY, data TEXT NOT NULL, created BIGINT NOT NULL)""",
)
DEFAULT = {"territory": "Côte d’Ivoire", "reference": "", "weights": {}}


def policy(data):
    if not isinstance(data, dict) or set(data) != set(DEFAULT):
        raise AccountError(422, "Configuration attendue.")
    for field in ("territory", "reference"):
        v = data[field]
        if not isinstance(v,str) or len(v)>120 or not v.isprintable() and v != "":
            raise AccountError(422,"Libellé incorrect.")
    weights = data["weights"]
    if (not data["territory"].strip() or not isinstance(weights,dict) or len(weights)>80
        or any(not re.fullmatch(r"[\w .’À-ÿ-]{1,64}", k) or type(v) is not int or not 1<=v<=100
               for k,v in weights.items())):
        raise AccountError(422, "Un coefficient doit être compris entre 1 et 100.")
    return data


def handle(db, body):
    from server import catalog
    from live_catalog import released
    if body == {"action": "merchantStatus"}:
        state = billing.merchant_status()
        state["pass_courses"] = len(released(catalog(db, None), "pass"))
        return state
    now = int(time.time())
    accounts.initialize(db)
    community_api._initialize(db)
    billing._init(db)
    support_api._initialize(db)
    study_api._initialize(db)
    if not getattr(db,"postgres",False):
        for sql in SCHEMA:
            db.execute(sql)
    if not isinstance(body,dict):
        raise AccountError(400,"Objet attendu.")
    action=body.get('action')
    db.execute("BEGIN" if action=="get" else "BEGIN IMMEDIATE")
    def one(sql,args=()):
        return db.execute(sql,args).fetchone()[0]
    def many(sql,args=()):
        return [dict(r) for r in db.execute(sql,args)]
    revision = one("SELECT COALESCE(MAX(revision),0) FROM mission_policy")
    if action=="configure" and set(body)=={"action","revision","policy"}:
        if type(body["revision"]) is not int or revision!=body["revision"]:
            raise AccountError(409,"Actualisez la configuration avant de continuer.")
        data=policy(body["policy"])
        revision+=1
        db.execute("INSERT INTO mission_policy VALUES (?,?,?)",(revision,json.dumps(data),now))
        db.execute("DELETE FROM mission_policy WHERE revision<=?",(revision-20,))
    elif action=="revoke" and set(body)=={"action","id"}:
        if not isinstance(body["id"],str) or not re.fullmatch('[a-f0-9]{32}',body["id"]):
            raise AccountError(400,"Compte incorrect.")
        db.execute("DELETE FROM sessions WHERE learner=?",(body["id"],))
        db.execute("INSERT INTO community_audit VALUES (?,?,?,?)",
                   (secrets.token_hex(16),now,"revokeSessions",body["id"]))
    elif body!={"action":"get"}:
        raise AccountError(400,"Opération inconnue.")
    versions=many("SELECT revision,created,data FROM mission_policy ORDER BY revision DESC")
    for v in versions:
        v["data"]=json.loads(v["data"])
    docs=released(catalog(db,None),"free")
    subjects={}
    for r in docs:
        s=r["content"]["subject"]
        subjects[s]=subjects.get(s,0)+1
    return dict(
        revision=revision,policy=versions[0]["data"] if versions else DEFAULT,versions=versions,
        accounts=one("SELECT count(*) FROM learners"),
        sessions=many("""SELECT learner AS id,count(*) AS sessions,max(expires) AS expiry
            FROM sessions WHERE expires>? GROUP BY learner ORDER BY max(expires) DESC LIMIT 100""",(now,)),
        roles=many("SELECT role,count(*) AS n FROM community_members GROUP BY role ORDER BY role"),
        classes=one("SELECT count(*) FROM community_classes"),
        tasks=one("SELECT count(*) FROM community_tasks"),
        pending=one("SELECT count(*) FROM versions WHERE state='pending'"),
        lessons=len(docs),subjects=subjects,
        series=many("SELECT exam,series,count(*) AS n FROM study_profiles GROUP BY exam,series ORDER BY exam,series"),
        orders=many("SELECT status,count(*) AS n,CAST(sum(amount) AS BIGINT) AS amount FROM billing_orders GROUP BY status"),
        ledger=many("SELECT ref,amount,status,created FROM billing_orders ORDER BY created DESC LIMIT 50"),
        campaigns=[{k:v for k,v in item.items() if k!='code'} for item in billing.campaigns().values()],
        tickets=one("SELECT count(*) FROM support_tickets WHERE status='open'"),
        provider=os.getenv("MISSION_AI_PROVIDER","openai") if os.getenv("MISSION_AI_PROVIDER") in ("neon","openai") else "openai",
        generation=os.getenv("MISSION_AI_ENABLED")=="1",
        checkout=bool(billing._config()),
        services=[k for k in ("ADMIN","SUPPORT","AUTHOR","REVIEWER") if os.getenv('MISSION_'+k)],
        db="PostgreSQL" if getattr(db,'postgres',False) else "SQLite",time=now)
