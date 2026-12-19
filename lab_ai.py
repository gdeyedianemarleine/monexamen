"""Optional, account-bound laboratory scenarios. No free-form learner prompts."""

import json
import os
import re
import time
from http.client import HTTPSConnection, HTTPException

from accounts import AccountError, authenticate, digest

# Actual dial values. Length is encoded in centimetres to keep the wire format integral.
SCENES = {
    "projectile": ("balle idéale lancée et reçue à la même hauteur",
                   "vitesse en m/s", range(8, 17), range(19, 29), "angle de tir", "portée"),
    "pendulum": ("pendule simple dans le vide",
                 "longueur en cm", range(35, 96, 5), range(115, 226, 5), "amplitude", "période"),
    "orbit": ("satellite en orbite circulaire autour de la Terre",
              "altitude en km", range(400, 2001, 100), range(3000, 16001, 500), "inclinaison", "période"),
}
GOALS = {
    "compare": "Prédire puis comparer deux essais à angle constant.",
    "target": "Retrouver un réglage inconnu à partir d'une mesure cible à angle constant.",
}
USER_LIMIT = 5
GLOBAL_LIMIT = 200


def _reserve(db, learner):
    # Same storage and expiry mechanism as session throttles on SQLite and Postgres.
    now = int(time.time())
    deadline = (now // 86400 + 1) * 86400
    db.execute("BEGIN IMMEDIATE")
    try:
        db.execute("DELETE FROM throttles WHERE deadline<=?", (now,))
        for name, limit in (("lab-ai/user/" + learner, USER_LIMIT),
                            ("lab-ai/service", GLOBAL_LIMIT)):
            key = digest(name)
            db.execute(
                """INSERT INTO throttles(bucket,deadline,attempts) VALUES(?,?,1)
                   ON CONFLICT(bucket) DO UPDATE SET attempts=attempts+1""",
                (key, deadline),
            )
            if db.execute("SELECT attempts FROM throttles WHERE bucket=?", (key,)).fetchone()[0] > limit:
                raise AccountError(429, "Quota quotidien atteint. Essaie le générateur hors ligne.")
        db.commit()
    except Exception:
        db.rollback()
        raise


def _properties(scene):
    _, label, small, large, second, _ = SCENES[scene]
    return {
        "context": {"type": "string", "description": "Phrase de contexte scolaire fictif, 20 à 150 caractères."},
        "low": {"type": "integer", "enum": list(small), "description": label},
        "high": {"type": "integer", "enum": list(large), "description": label},
        "angle": {"type": "integer", "enum": list(range(15, 66, 5)), "description": second + " en degrés"},
        "descending": {"type": "boolean", "description": "Commencer par la valeur haute."},
        "camera": {"type": "string", "enum": ["front", "left", "right"]},
        "light": {"type": "string", "enum": ["aube", "azur", "aurore"]},
    }


def _payload(scene, goal):
    system, variable, _, _, angle, metric = SCENES[scene]
    properties = _properties(scene)
    return {
        "model": "gpt-4.1-mini",
        "store": False,
        "max_output_tokens": 320,
        "instructions": (
            "Conçois une simulation scolaire de physique en français. Génère une mise en situation "
            "originale en une phrase descriptive finissant par un point, sans nom propre, chiffres, "
            "adresse, lien, consigne, conseil pratique ni résultat. Reste dans la simulation virtuelle. "
            "Choisis deux valeurs contrastées et plausibles, un angle fixe, un ordre, une caméra et "
            "une ambiance lumineuse cohérents avec ce récit. Varie les exemples. Le simulateur calcule "
            "les mesures, pose la question et corrige la réponse."
        ),
        "input": f"Système : {system}. Objectif : {GOALS[goal]} Variable : {variable}. "
                 f"Constante : {angle}. Mesure : {metric}.",
        "text": {"format": {"type": "json_schema", "name": "scenario_physique", "strict": True,
                            "schema": {"type": "object", "properties": properties,
                                       "required": list(properties), "additionalProperties": False}}},
    }


def _provider():
    name = os.getenv("MISSION_AI_PROVIDER", "openai")
    if os.getenv("MISSION_AI_ENABLED") == "1":
        if name == "neon":
            url = os.getenv("NEON_AI_GATEWAY_BASE_URL", "")
            match = re.fullmatch(
                r"https://((?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+neon\.tech)/?", url)
            key = os.getenv("NEON_AI_GATEWAY_TOKEN", "").strip()
            if match and len(match[1]) <= 253 and key:
                return match[1], key
        elif name == "openai":
            key = os.getenv("OPENAI_API_KEY", "").strip()
            if key:
                return "api.openai.com", key
    raise AccountError(503, "Génération en ligne désactivée.")


def _generate(host, key, payload):
    neon = host != "api.openai.com"
    path = "/v1/chat/completions" if neon else "/v1/responses"
    if neon:
        fmt = payload["text"]["format"]
        payload = {
            "model": "gpt-5-4-nano", "max_completion_tokens": 640,
            "messages": [{"role": "system", "content": payload["instructions"]},
                         {"role": "user", "content": payload["input"]}],
            "response_format": {"type": "json_schema", "json_schema":
                                {k: fmt[k] for k in ("name", "strict", "schema")}},
        }
    conn = HTTPSConnection(host, timeout=10)
    try:
        conn.request("POST", path, json.dumps(payload).encode(),
                     {"Content-Type": "application/json", "Authorization": "Bearer " + key})
        response = conn.getresponse()
        raw = response.read(65537)
        if response.status != 200 or len(raw) > 65536:
            raise ValueError()
        document = json.loads(raw)
        if neon:
            choice, = document["choices"]
            message = choice["message"]
            if (choice["finish_reason"] != "stop" or message["role"] != "assistant"
                    or message.get("refusal") or message.get("tool_calls")):
                raise ValueError()
            return json.loads(message["content"])
        if document["status"] != "completed":
            raise ValueError()
        messages = [item for item in document["output"] if item["type"] == "message"]
        message, = messages
        content, = message["content"]
        if message["role"] != "assistant" or content["type"] != "output_text":
            raise ValueError()
        return json.loads(content["text"])
    except (HTTPException, OSError, ValueError, KeyError, TypeError, RecursionError):
        raise AccountError(502, "Scénario indisponible. Essaie le générateur hors ligne.") from None
    finally:
        conn.close()


def _valid(result, scene):
    properties = _properties(scene)
    if not isinstance(result, dict) or set(result) != set(properties):
        return False
    for name, prop in properties.items():
        expected = {"integer": int, "boolean": bool, "string": str}[prop["type"]]
        if type(result[name]) is not expected or ("enum" in prop and result[name] not in prop["enum"]):
            return False
    return bool(re.fullmatch(r"[A-Za-zÀ-ÖØ-öø-ÿŒœ][A-Za-zÀ-ÖØ-öø-ÿŒœ ’',-]{18,148}[.]", result["context"]))


def handle(db, auth, body):
    user = authenticate(db, {"action": "session"}, auth, "")["id"]
    if not isinstance(body, dict) or set(body) != {"scene", "goal", "consent"}:
        raise AccountError(400, "Paramètres de scénario invalides.")
    if body["consent"] is not True:
        raise AccountError(403, "Accord explicite requis pour cette demande.")
    scene, goal = body["scene"], body["goal"]
    if not isinstance(scene, str) or scene not in SCENES or not isinstance(goal, str) or goal not in GOALS:
        raise AccountError(400, "Expérience ou objectif inconnu.")
    host, key = _provider()
    _reserve(db, user)
    result = _generate(host, key, _payload(scene, goal))
    if not _valid(result, scene):
        raise AccountError(502, "Scénario non conforme. Essaie le générateur hors ligne.")
    return {"scenario": dict(scene=scene, goal=goal, **result)}
