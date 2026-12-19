"""Activités locales v1. Les réponses proviennent du support, sans appel externe."""

import json
import re
from copy import deepcopy
from pathlib import Path
from random import Random

_CAT = json.loads(
    (Path(__file__).parent / "web/catalog.json").read_text(encoding="utf8")
)
_SUBJECTS = _CAT["subjects"] + _CAT["technicalSubjects"]
_MODES = {
    "exercice": (
        "Exercice guidé",
        "Justifie ta réponse au brouillon puis compare ta démarche au corrigé.",
    ),
    "devoir": (
        "Devoir",
        "Travaille sans aide. Rédige chaque justification avant de valider ta réponse.",
    ),
    "quiz": (
        "Quiz",
        "Choisis ou saisis la réponse, puis vérifie ton raisonnement avec le corrigé.",
    ),
    "jeu": (
        "Mots mystères",
        "Déchiffre les lettres mélangées. Retourne la carte si tu veux un indice, "
        "puis passe à l’étape suivante pour saisir le mot. Chaque manche vaut un point de plus.",
    ),
}
_WORD = re.compile(r"\b[^\W\d_]{4,32}\b")
_SKIP = set(
    "dans avec être sont permet peut pour plus moins aussi entre sous sans leur leurs "
    "dont quelle quels quelles alors quand comme cette elle elles nous vous ainsi "
    "donne donnez calcule calculez trouve trouvez complète compléter exemple "
    "exercice question chapitre cours figure solution réponse mesure souvent "
    "the from which that this these with they have where what".split()
)
_QUIZ = ("choice", "boolean", "gap")


def _short(s, limit):
    return s if len(s) <= limit else s[: limit - 1].rstrip() + "…"


def _check_sources(sources):
    if not isinstance(sources, list) or not 1 <= len(sources) <= 10:
        raise ValueError("Sélectionner entre 1 et 10 supports.")
    total = 0
    for source in sources:
        if not isinstance(source, dict) or not all(
            isinstance(source.get(k), str) and source[k].strip()
            for k in ("title", "level", "subject")
        ):
            raise ValueError("Titre, niveau et discipline requis pour chaque support.")
        if source["level"] not in ("BEPC", "BAC") or source["subject"] not in _SUBJECTS:
            raise ValueError("Niveau ou discipline inconnu.")
        if any(source[k] != sources[0][k] for k in ("subject", "level")):
            raise ValueError(
                "Choisir des supports de même niveau et de même discipline."
            )
        text = source.get("text", "")
        if not isinstance(text, str) or len(text) > 200000:
            raise ValueError("Chaque texte doit contenir au plus 200 000 caractères.")
        total += len(text)
        lesson = source.get("lesson")
        if lesson is not None and (
            not isinstance(lesson, dict)
            or not isinstance(lesson.get("blocks"), list)
            or any(lesson.get(k) != source[k] for k in ("subject", "level"))
        ):
            raise ValueError("Cours absent ou incompatible avec le support.")
    if total > 600000:
        raise ValueError("La sélection dépasse 600 000 caractères.")


def _triples(source):
    """Lignes Q/R fournies par l'auteur, jamais inférées depuis un corrigé libre."""
    if source.get("lesson"):
        return
    for line in source.get("text", "").splitlines():
        if line.count("|") != 2:
            continue
        q, a, reason = (part.strip() for part in line.split("|"))
        if (q.casefold(), a.casefold(), reason.casefold()) == (
            "question",
            "réponse",
            "explication",
        ):
            continue
        if (
            q
            and a
            and reason
            and len(q) <= 3000
            and len(a) <= 4000
            and len(reason) <= 3200
        ):
            yield q, a, reason


def _excerpts(source):
    lesson = source.get("lesson")
    if lesson:
        # Ne jamais traiter comme des faits les distracteurs d'un QCM.
        texts = (
            b["data"]["feedback"] if b["type"] in _QUIZ else b["data"]["text"]
            for b in lesson["blocks"]
            if b["type"]
            in ("definition", "text", "summary", "example", "guided", *_QUIZ)
        )
    else:
        text = source.get("text", "")
        if str(source.get("id", "")).startswith("solution:"):
            # Ignore editorial warnings and section headings when selecting clues.
            text = text[text.index("## "):] if "## " in text else ""
        # Écarter toute la ligne avant la segmentation, y compris si la question
        # ou son explication contient plusieurs phrases.
        texts = (
            line for line in text.splitlines() if "|" not in line and not line.startswith("## ")
        )
    for text in texts:
        for line in re.split(r"(?<=[.!?])\s+|[\r\n]+", text):
            line = " ".join(line.split())
            if not 15 <= len(line) <= 350 or line.endswith(("?", ":", "…")):
                continue
            if "://" in line or "@" in line or len(line.split()) < 4:
                continue
            words = [w for w in _WORD.findall(line) if w.lower() not in _SKIP]
            if words:
                yield line, words


def _candidates(source, mode):
    for prompt, answer, reason in _triples(source):
        if mode == "jeu" and not (
            answer.isalpha() and 3 <= len(answer) <= 32 and len(set(answer.lower())) > 1
        ):
            continue
        yield "explicit", dict(text=prompt, answer=answer, feedback=reason), reason
    blocks = (source.get("lesson") or {}).get("blocks", [])
    if mode != "jeu":
        for b in blocks:
            if b["type"] in _QUIZ:
                data = deepcopy(b["data"])
                if len(data["text"]) < 3800 and len(data["feedback"]) < 3200:
                    yield b["type"], data, data["feedback"]
    title = source["title"].lower()
    seen = set()
    for line, words in _excerpts(source):
        # Une seule lacune par phrase. Éviter les indices accidentels par répétition.
        unique = [
            w
            for w in words
            if w.lower() not in seen
            and line.lower().count(w.lower()) == 1
            and len(set(w.lower())) > 1
        ]
        if not unique:
            continue
        word = max(unique, key=lambda w: (w.lower() in title, len(w)))
        seen.add(word.lower())
        prompt = line.replace(word, "____", 1)
        yield "missing", dict(
            text=prompt,
            answer=word,
            feedback=f"Passage à vérifier dans le support « {line} »",
        ), line


def _select(sources, mode, count):
    if count < len(sources):
        raise ValueError("Prévoir au moins une question par support sélectionné.")
    streams = [iter(_candidates(s, mode)) for s in sources]
    selected, used = [], set()
    while len(selected) < count:
        before = len(selected)
        for i, stream in enumerate(streams):
            for kind, data, memory in stream:
                key = (
                    ("mot", data["answer"].lower())
                    if mode == "jeu"
                    else ("texte", data["text"].lower())
                )
                if key in used:
                    continue
                used.add(key)
                selected.append((i, kind, data, memory))
                break
            else:
                if before == 0:
                    raise ValueError(
                        f"Le support {i+1} ne fournit aucune question distincte. Ajouter des phrases explicatives."
                    )
            if len(selected) == count:
                break
        if len(selected) == before:
            raise ValueError(
                f"Seulement {before} question(s) distincte(s) possible(s). "
                "Ajouter des phrases explicatives ou réduire le nombre demandé."
            )
    return selected


def _block(kind, ident, text, points=0, **extra):
    return dict(
        id=ident,
        type=kind,
        schema=1,
        alt="",
        settings={"points": points} if points else {},
        data=dict(text=text, **extra),
    )


def _challenge(word, prompt, n, count):
    letters = list(word.lower())
    Random(word).shuffle(letters)
    if "".join(letters) == word.lower():
        letters = letters[1:] + letters[:1]
    return _block(
        "card",
        f"indice-{n}",
        f"Manche {n}/{count} · {n} pt(s)\n{' · '.join(letters)}\n{prompt}",
        answer=f"Le mot commence par « {word[0]} » et finit par « {word[-1]} ».",
    )


def generate(sources: list[dict], mode: str, count: int) -> dict:
    """Construire une leçon v1 en alternant les supports, sans modifier les originaux."""
    if not isinstance(mode, str) or mode not in _MODES:
        raise ValueError("Choisir exercice, devoir, quiz ou jeu.")
    if type(count) is not int or not 1 <= count <= 10:
        raise ValueError("Demander de 1 à 10 questions.")
    _check_sources(sources)
    selected = _select(sources, mode, count)
    label, rules = _MODES[mode]
    indices = list(dict.fromkeys(item[0] for item in selected))
    refs = {}
    for i in indices:
        s = sources[i]
        ref = s.get("reference") or s.get("id") or ""
        refs[i] = _short(f"{s['title']} · {ref}".strip(" ·"), 700)
    topics = " / ".join(sources[i]["title"] for i in indices)
    tracks = list(dict.fromkeys(s.get("series") for s in sources if s.get("series") not in (None, "", "Non précisée", "Toutes")))
    if tracks and sources[0]["level"] == "BAC":
        topics = "BAC " + " / ".join(tracks) + " · " + topics
    skill = _short(f"Réinvestir les notions étudiées dans {topics}", 200)
    total = count * (count + 1) // 2 if mode == "jeu" else count
    blocks = [
        _block(
            "situation",
            "depart",
            f"{label} · {count} question(s) · {total} pt(s)\n{rules}",
        ),
        _block("objective", "objectif", skill),
    ]
    memory = []
    # Les autres termes du corpus servent de distracteurs, sans inventer de faits.
    pool, answers = {}, {}
    if mode == "quiz":
        for i in indices:
            for _, response, _ in _triples(sources[i]):
                if len(response) <= 300:
                    answers.setdefault(response.lower(), response)
                if len(answers) >= 64:
                    break
            for _, words in _excerpts(sources[i]):
                for w in words:
                    pool.setdefault(w.lower(), w)
                if len(pool) >= 64:
                    break
    for n, (i, kind, data, takeaway) in enumerate(selected, 1):
        if kind in ("missing", "explicit"):
            explicit = kind == "explicit"
            kind = "gap"
            word = data["answer"]
            if mode == "jeu":
                blocks.append(_challenge(word, data["text"], n, count))
            if mode == "exercice" and not explicit:
                blocks.append(
                    _block(
                        "card",
                        f"aide-{n}",
                        f"Lis cet extrait et propose le terme manquant. Retourne la carte pour un indice.\n{data['text']}",
                        answer=f"Cherche un mot de {len(word)} lettres commençant par « {word[0]} ». Relis la phrase pour vérifier les accords.",
                    )
                )
            if mode == "quiz" and len(word) <= 300:
                choices = answers if explicit else pool
                others = [
                    v
                    for k, v in choices.items()
                    if k != word.lower() and k not in data["text"].lower()
                ]
                if others:
                    opts = [word] + others[:3]
                    Random(data["text"]).shuffle(opts)
                    kind = "choice"
                    data.update(options=opts, answer=opts.index(word))
            if not explicit:
                data["text"] = "Retrouve le mot exact du support.\n" + data["text"]
        if mode == "exercice":
            example = next(
                (
                    b["data"]["text"]
                    for b in (sources[i].get("lesson") or {}).get("blocks", [])
                    if b["type"] == "example"
                ),
                None,
            )
            if example and not any(b["id"] == f"guide-{i}" for b in blocks):
                blocks.append(_block("example", f"guide-{i}", example))
        data["text"] = f"{n}/{count} · " + data["text"]
        data["feedback"] += f"\nSource · {refs[i]}"
        blocks.append(
            _block(kind, f"question-{n}", points=n if mode == "jeu" else 1, **data)
        )
        memory.append(f"• {_short(takeaway, 365)}")
    blocks.append(
        _block(
            "summary",
            "bilan",
            "Bilan · À retenir\n"
            + "\n".join(dict.fromkeys(memory))
            + "\nReprends les réponses manquées et explique-les avec tes mots.",
        )
    )
    return dict(
        schema=1,
        title=_short(f"{label} · {topics}", 200),
        level=sources[0]["level"],
        subject=sources[0]["subject"],
        skill=skill,
        source=_short(" / ".join(refs.values()), 200),
        blocks=blocks,
    )
