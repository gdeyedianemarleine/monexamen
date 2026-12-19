"""Test the compiled live campus against an isolated HTTPS loopback server.

See docs/qa-campus.md for the two catalogue scopes and the optional document
directory. The acceptance markers below are intentionally independent of the
running application. A changed heading or default tab deserves manual review.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing, contextmanager
import hashlib
from http.server import ThreadingHTTPServer
import json
import mimetypes
import os
from pathlib import Path
import re
import secrets
import shutil
import ssl
import subprocess
import tempfile
import threading
from unittest.mock import patch
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright
import server
import release_lessons
import tech_lessons

ROOT = Path(__file__).resolve().parent

EXPECTED = [
    'tab "Accueil" [selected]',
    'heading "Apprends à ton rythme"',
    "Quitter la session ?",
    "Quitter la session ?",
    "Quitter la session ?",
    "Quitter la session ?",
    'heading "Quel examen prépares-tu ?"',
    'heading "Quel examen prépares-tu ?"',
    'heading "Objectif initial"',
    'heading "Diagnostic initial"',
    'tab "Accueil" [selected]',
    'tab "Profil" [selected]',
    'heading "Préférences"',
    'heading "Notifications"',
    'heading "Agenda"',
    'heading "Progression"',
    'heading "Objectifs"',
    'heading "Favoris"',
    'heading "Historique des activités"',
    'heading "Téléchargements"',
    'heading "Catalogue des matières et ressources ivoiriennes"',
    'heading "Liste des chapitres"',
    'heading "Lecteur de cours interactif"',
    'heading "Lecteur vidéo pédagogique"',
    'heading "Lecteur audio"',
    'heading "Visionneuse PDF"',
    'heading "Synthèses et résumés"',
    'heading "Annotations et notes personnelles"',
    'heading "Quiz de fin de cours"',
    'heading "Résultats du quiz"',
    'heading "Banque d\'exercices"',
    'heading "Filtres avancés"',
    'heading "Sélection de difficulté"',
    'heading "QCM interactif"',
    'heading "Réponses ouvertes"',
    'heading "Indices pédagogiques"',
    'heading "Correction détaillée"',
    'heading "Carnet des erreurs"',
    'heading "Exercices favoris"',
    'heading "Historique des tentatives"',
    'heading "Annales"',
    'heading "Sessions passées"',
    'heading "Séries des annales"',
    'heading "Disciplines des annales"',
    'heading "Sujet"',
    'heading "Corrigé d’annale"',
    'heading "Barème détaillé"',
    'heading "Téléchargement des sujets"',
    'heading "Entraînement sur annales"',
    'heading "Résultats et remédiation"',
    "E051 / MISSION",
    "E052 / MISSION",
    "E053 / MISSION",
    "E054 / MISSION",
    "E055 / MISSION",
    "E056 / MISSION",
    "E057 / MISSION",
    "E058 / MISSION",
    "E059 / MISSION",
    "E060 / MISSION",
    "E061 / MISSION",
    "E062 / MISSION",
    "E063 / MISSION",
    "E064 / MISSION",
    "E065 / MISSION",
    "E066 / MISSION",
    "E067 / MISSION",
    "E068 / MISSION",
    "E069 / MISSION",
    "E070 / MISSION",
    'heading "Mes records"',
    'heading "Mes disciplines"',
    'heading "Mes activités"',
    'heading "Mes parcours"',
    'heading "Défis"',
    'heading "Badges"',
    'heading "Trophées"',
    'heading "Niveaux"',
    'heading "Statistiques des défis"',
    'heading "Récompenses"',
    "E081 / MISSION",
    "E082 / MISSION",
    "E083 / MISSION",
    "E084 / MISSION",
    "E085 / MISSION",
    "E086 / MISSION",
    "E087 / MISSION",
    "E088 / MISSION",
    "E089 / MISSION",
    'tab "Explorer" [selected]',
    "E091 / MISSION",
    "E092 / MISSION",
    "E093 / MISSION",
    "E094 / MISSION",
    "E095 / MISSION",
    "E096 / MISSION",
    "E097 / MISSION",
    "E098 / MISSION",
    "E099 / MISSION",
    "E100 / MISSION",
    'checkbox "Vue d’ensemble" [checked]',
    'checkbox "Associer" [checked]',
    'checkbox "Résultats" [checked]',
    'checkbox "Rapport" [checked]',
    'checkbox "Alertes" [checked]',
    'checkbox "Objectifs" [checked]',
    'checkbox "Offre famille" [checked]',
    'checkbox "Accès" [checked]',
    'checkbox "Confidentialité" [checked]',
    'checkbox "Mon compte" [checked]',
    'checkbox "Mon activité" [checked]',
    'checkbox "Mes cours" [checked]',
    'checkbox "Studio de leçon" [checked]',
    'checkbox "Exercice" [checked]',
    'checkbox "Devoir" [checked]',
    'checkbox "Ressources" [checked]',
    'checkbox "Relecture" [checked]',
    'checkbox "Correction" [checked]',
    'checkbox "Analyse" [checked]',
    'checkbox "Mon rôle" [checked]',
    'checkbox "Mes classes" [checked]',
    'checkbox "Créer ou rejoindre" [checked]',
    'checkbox "Élèves" [checked]',
    'checkbox "Enseignants" [checked]',
    'checkbox "Travaux" [checked]',
    'checkbox "Notes" [checked]',
    'checkbox "Résultats" [checked]',
    'checkbox "Listes CSV" [checked]',
    'checkbox "Capacité" [checked]',
    'checkbox "Réglages" [checked]',
    'heading "Administration"',
    'heading "Gestion des utilisateurs"',
    'heading "Gestion des rôles"',
    'heading "Matrice des permissions"',
    'heading "Publication des contenus"',
    'heading "Administration"',
    'heading "Rapprochement des paiements"',
    'heading "Journal financier"',
    'heading "Campagnes marketing"',
    'heading "Tickets d\'assistance"',
    'heading "Pilotage global"',
    'heading "Gestion des pays et territoires"',
    'heading "Gestion des référentiels"',
    'heading "Gestion des séries"',
    'heading "Gestion des coefficients"',
    'heading "Configuration des fournisseurs IA"',
    'heading "Administration"',
    'heading "Protection des accès"',
    'heading "Sauvegardes et restauration"',
    'heading "Monitoring et supervision"',
]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


@contextmanager
def local(build, images=None, base_only=False):
    class Local(server.Handler):
        def send_header(self, key, value):
            # The public web build and its documents normally share an origin.
            # The loopback test intercepts that single document path, never contacting the host.
            if (
                images
                and key == "Content-Security-Policy"
                and self.path.startswith("/app/")
            ):
                value += "; connect-src 'self' blob: data: https://monexamen.vercel.app/documents/"
            super().send_header(key, value)

        def guard(self):
            self.headers["X-Forwarded-Proto"] = "https"
            super().guard()

        def read(self):
            if self.path.startswith("/app/"):
                name = urlsplit(self.path).path[5:] or "index.html"
                path = (build / name).resolve()
                if path.is_relative_to(build) and path.is_file():
                    return self.respond(
                        path.read_bytes(),
                        mime=mimetypes.guess_type(path.name)[0]
                        or "application/octet-stream",
                    )
                return self.respond("absent", 404)
            super().read()

    with tempfile.TemporaryDirectory() as tmp, ThreadingHTTPServer(
        ("127.0.0.1", 0), Local
    ) as svc:
        origin = f"https://127.0.0.1:{svc.server_port}"
        cert = Path(tmp) / "cert.pem"
        key = Path(tmp) / "key.pem"
        subprocess.run(
            [
                "openssl",
                "req",
                "-x509",
                "-newkey",
                "rsa:2048",
                "-nodes",
                "-days",
                "1",
                "-subj",
                "/CN=127.0.0.1",
                "-keyout",
                key,
                "-out",
                cert,
            ],
            check=True,
            stderr=subprocess.DEVNULL,
        )
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(cert, key)
        svc.socket = tls.wrap_socket(svc.socket, server_side=True)
        isolated = {
            k: v
            for k, v in os.environ.items()
            if not k.startswith(("MISSION_", "GENIUSPAY_", "DATABASE_URL", "OPENAI_"))
        }
        roles = {
            key: secrets.token_urlsafe(32)
            for key in ("ADMIN", "REVIEWER", "AUTHOR", "SUPPORT")
        }
        isolated.update({"MISSION_" + k: v for k, v in roles.items()})
        isolated.update(
            MISSION_ORIGIN=origin,
            MISSION_MODE="controlled",
            MISSION_LIVE="1",
            MISSION_DB=tmp + "/qa.db",
            MISSION_REVIEW_SHA256=sha(ROOT / "content/release.json"),
            MISSION_TECH_SHA256=sha(ROOT / "content/technical.json"),
        )
        with patch.dict(os.environ, isolated, clear=True), patch.object(
            server, "DB", isolated["MISSION_DB"]
        ):
            server.validate_config()
            docs = [doc for doc, _ in release_lessons.collection().values()] + [
                r["content"] for r in tech_lessons.collection()
            ]
            if not base_only and (ROOT / "content/extension.json").is_file():
                import extension_lessons

                os.environ["MISSION_EXTENSION_SHA256"] = sha(
                    ROOT / "content/extension.json"
                )
                docs.extend(r["content"] for r in extension_lessons.collection())
            with closing(server.connect()) as db, db:
                db.executemany(
                    "INSERT INTO versions VALUES(?,1,1,'published',?,'')",
                    [(f"qa{i}", json.dumps(doc)) for i, doc in enumerate(docs)],
                )
            t = threading.Thread(target=svc.serve_forever, daemon=True)
            t.start()
            try:
                yield origin, roles, len(docs)
            finally:
                svc.shutdown()
                t.join()


class Browser:
    def __init__(self, p, origin, alias, key):
        self.p = p
        self.origin = origin
        self.alias = alias
        self.key = key
        self.errors = []
        self.p.on("pageerror", lambda e: self.errors.append(type(e).__name__))
        self.p.set_default_timeout(12000)

    def api(self, route, token="", status=200, **fields):
        headers = {"Authorization": "Bearer " + token} if token else {}
        r = self.p.request.post(
            self.origin + "/api/" + route, data=fields, headers=headers
        )
        assert r.status == status, (route, fields.get("action"), r.status, status)
        return r.json()

    def prepare(self):
        self.password = secrets.token_urlsafe()
        self.token = self.api(
            "accounts", action="register", alias=self.alias, secret=self.password
        )["token"]
        self.group = self.community(
            "createClass", name="Terminale F2", school="École test"
        )["classes"][0]["id"]
        self.task = self.community(
            "publishTask",
            id=self.group,
            category="exam",
            title="Mesure",
            prompt="Quelle unité mesure une tension ?",
            due=0,
        )["selected"]

    def community(self, action, **args):
        return self.api("community", self.token, action=action, **args)

    def body(self):
        return self.p.locator("body").aria_snapshot()

    def click(self, text):
        self.p.get_by_text(text, exact=False).first.click()

    def wait(self, ms=430):
        self.p.wait_for_timeout(ms)

    def fill(self, value, index=0):
        p = self.p
        box = p.get_by_role("textbox").nth(index)
        box.click()
        self.wait(260)
        p.keyboard.press("Control+a")
        p.keyboard.press("Backspace")
        self.wait(60)
        p.keyboard.insert_text(value)
        self.wait(170)

    def enter(self, returning=False):
        p = self.p
        p.goto(self.origin + "/app/")
        p.locator("flt-semantics-placeholder").evaluate("e=>e.click()")
        if not returning:
            self.click("Passer")
        p.get_by_role("button", name="Se connecter").first.wait_for()
        self.wait()
        self.fill(self.alias)
        self.fill(self.password, 1)
        self.click("Se connecter")
        if not returning:
            p.get_by_role("button", name="BAC Classe").click()
            p.get_by_role("checkbox", name="F2", exact=True).first.click()
            self.click("Enregistrer mon choix")
        p.get_by_role("button", name="Recherche").first.wait_for()
        self.wait()
        assert self.api("study", self.token, action="get")["series"] == "F2"
        self.index()

    def index(self):
        self.p.mouse.click(348, 815)
        self.wait()
        self.click("Tous les espaces")
        self.p.get_by_text("Toutes les rubriques").first.wait_for()
        self.wait()

    def open(self, n):
        label = f"E{n:03}"
        p = self.p
        for _ in range(3):
            self.fill(label)
            target = p.get_by_role("button", name=re.compile(label + " ")).first
            if target.count():
                break
        target.click(timeout=3200)
        self.wait(560)
        s = self.body()
        assert (
            s.strip()
            and "Toutes les rubriques" not in s
            and "indisponible dans la version connectée" not in s
        ), label
        return s

    def continuity(self):
        """Save a favorite and a note, then actually restart the application."""
        title = "Expresar un deseo"
        self.open(23)
        button = self.p.get_by_role("button", name=title).first
        assert button.count()
        button.get_by_role("button", name="Ajouter aux favoris").click()
        button.get_by_role("button", name="Retirer des favoris").wait_for()
        self.back(23)
        self.open(28)
        self.p.get_by_role("button", name=title).first.click()
        self.wait()
        note = "Révision du subjonctif"
        self.fill(note)
        self.click("Enregistrer")
        self.wait()
        assert note in self.body()
        self.back(28)
        self.enter(returning=True)
        assert title in self.open(18)
        self.p.get_by_role("button", name="Retirer des favoris").first.click()
        self.wait()
        assert title not in self.body()
        self.back(18)
        assert note in self.open(28)
        self.back(28)

    def act(self, n, before):
        # Each action must change what the accessibility tree actually exposes.
        def press(label, role="button"):
            loc = self.p.get_by_role(
                role, name=re.compile("^" + re.escape(label) + "(?:$| )")
            ).first
            loc.click(timeout=4500)
            self.wait(420)

        def changed(action, match=None):
            result = self.body()
            assert (
                result.strip()
                and result != before
                and "Toutes les rubriques" not in result
            ), action
            if match:
                assert match in result, (n, action, match)
            assert "Impossible de joindre le service" not in result
            return action

        if n in [12, 90]:
            press("Documents de classe")
            self.p.get_by_role("heading", name="Documents de classe").first.wait_for()
            if self.images and (self.images / "classes.json").is_file():
                self.p.get_by_role("textbox").first.wait_for(timeout=5000)
                assert "Réessayer" not in self.body()
                press("3e · BEPC", "checkbox")
                assert re.search(
                    r"\b[1-9]\d* documents?\b", self.body()
                ), "Catalogue BEPC vide"
            self.p.go_back()
            self.wait(530)
            assert EXPECTED[n - 1] in self.body()
        if n == 26 and self.images:
            press("Lire le document")

            def number():
                self.p.get_by_role(
                    "img", name=re.compile("page numérisée")
                ).first.wait_for()
                page, total = map(
                    int,
                    re.search(r"page numérisée (\d+) sur (\d+)", self.body()).groups(),
                )
                return page, total

            first, total = number()
            step = 1 if first < total else -1
            press("Page suivante" if step == 1 else "Page précédente")
            assert number() == (first + step, total)
            return "Lire deux pages numérisées via images locales"
        if n == 117 or n >= 131:
            key = "REVIEWER" if n in [117, 135] else "SUPPORT" if n == 140 else "ADMIN"
            family = n in [131, 136, 147]
            launch = (
                "Charger les soumissions"
                if n == 117
                else "Ouvrir la session" if family else "Ouvrir cet espace"
            )
            lock = "Fermer la session" if family else "Verrouiller"
            assert launch in before and lock not in before
            self.fill(self.key[key])
            press(launch)
            self.p.get_by_role("button", name=lock).first.wait_for(timeout=4000)
            assert launch not in self.body()
            press(lock)
            assert launch in self.body() and lock not in self.body()
            return f"Accès {key}, puis verrouillage"
        if n in [1, 11]:
            press("Cours suivant")
            return changed("Cours suivant", "Cours 2 sur")
        if 3 <= n <= 6:
            assert "Quitter la session" in before
            press("Annuler")
            assert "Toutes les rubriques" in self.body()
            assert self.api("study", self.token, action="get")["series"] == "F2"
            return "Annuler la déconnexion, vérifier le parcours"
        if n in [7, 8]:
            press("BEPC" if n == 7 else "GC2", "button" if n == 7 else "checkbox")
            return changed(
                "Changer la sélection sans valider",
                None if n == 7 else '"GC2" [checked]',
            )
        checks = {
            9: "Mar",
            13: "Contraste renforcé",
            14: "Masquer les rappels de séance",
            15: "Marquer un rappel dans cet agenda",
            16: "30",
            17: "Dim",
            31: "Découverte",
            32: "Consolidation",
            33: "Autonomie",
            41: "Sujets de session",
            42: "Avec corrigé complet",
            43: "A1",
            44: "BEPC",
            52: "Exemple",
            53: "Allemand",
            57: "J’accepte le traitement",
            60: "Explication",
            61: "Allemand",
            82: "125 %",
            84: "Radians",
            85: "x²",
            88: "Langues",
            89: "Arts",
            90: "Exercices",
            96: "En attente",
            105: "Objectifs",
            108: "Confidentialité",
            110: "Accès",
            122: "Élèves",
            127: "Enseignants",
        }
        if n in checks:
            label = checks[n]
            press(label, "checkbox")
            return changed("Sélection · " + label)
        if n in (38, 39, 47, 48):
            press("Matière")
            return changed("Afficher les filtres de matière", "Toutes les matières")
        if n in [54, 55, 56]:
            self.fill("Quelle est la tension électrique ?")
            return changed("Préparer une transcription écrite", "tension électrique")
        if n == 100:
            self.fill("Demande de recette")
            self.fill("Question de test sur la durée du pass.", 1)
            press("Envoyer ma demande")
            self.wait()
            assert "Aucune demande" not in self.body()
            return changed("Créer un ticket", "Demande de recette")
        if n == 97:
            self.fill("QAEXPIRE")
            press("Vérifier")
            return changed("Contrôler un coupon inexistant")
        if n in [111, 112, 113, 114, 115, 116, 118, 119, 125, 126]:
            press("Ouvrir")
            self.wait(180)
            if n in [113, 114, 115, 116]:
                press("Créer ·")
                changed("Éditeur", "Prévisualiser")
                press("Annuler")
                return "Ouvrir la classe, préparer puis annuler une publication"
            if n in [111, 118, 119, 125, 126]:
                # SelectableText is not exposed consistently by CanvasKit.
                with self.p.expect_response(
                    lambda r: r.url == self.origin + "/api/community"
                    and r.request.method == "POST"
                    and r.request.post_data_json.get("action") == "taskView"
                ) as result:
                    press("Consulter")
                data = result.value.json()
                assert (
                    result.value.status == 200
                    and data["selected"] == self.task
                    and data["prompt"] == "Quelle unité mesure une tension ?"
                )
                self.p.get_by_role("button", name="Retour à la liste").first.wait_for()
                return changed(
                    "Consulter le devoir et vérifier son contenu côté API",
                    "Retour à la liste",
                )
            return changed("Filtrer les leçons de la classe", "Changer de classe")
        if n in (102, 123, 124, 128, 130):
            label = {
                102: "Inviter un parent",
                123: "Inviter un élève",
                124: "Inviter un enseignant",
                128: "Contrôler un CSV",
                130: "Modifier la fiche",
            }[n]
            press(label)
            changed(label, "Annuler")
            press("Annuler")
            return label + " · annuler avant modification"
        links = {
            2: "Suivant",
            10: "Démarrer",
            12: "Modifier mon examen ou ma série",
            18: "Lecteur de cours interactif",
            19: "Lecteur de cours interactif",
            20: "Expresar un deseo",
            21: "Espagnol",
            22: "Ajouter aux favoris",
            23: "Ajouter aux favoris",
            24: "Lecteur de cours interactif",
            25: "Expresar un deseo",
            26: "Consultation du sujet",
            27: "Expresar un deseo",
            28: "Expresar un deseo",
            29: "Expresar un deseo",
            30: "Quiz de fin de cours",
            34: "Lancer une série",
            35: "Lancer une série",
            36: "Lancer une série",
            37: "Espero que tú",
            40: "Carnet des erreurs",
            45: "Annales",
            46: "Annales",
            49: "Résultats et remédiation",
            50: "Entraînement sur annales",
            51: "Ouvrir le dialogue",
            58: "Explorer · Professeur IA",
            59: "Dialogue guidé",
            75: "Statistiques des défis",
            76: "Trophées",
            77: "Récompenses",
            79: "Défis",
            81: "Retourner",
            83: "Calculatrice",
            86: "Ouvrir l’expérience",
            87: "Animer",
            91: "Code promotionnel",
            92: "Transactions",
            93: "Transactions",
            94: "Mes droits",
            95: "Transactions",
            98: "Explorer · Abonnements",
            99: "Aide commerciale",
            101: "Associer un compte",
            103: "Associer un compte",
            104: "Associer un enfant",
            106: "Associer un compte",
            107: "Mon pass individuel",
            109: "Retirer un accès",
            120: "Gérer mes adhésions",
            121: "Travaux de classe",
            129: "Gérer les élèves",
        }
        if 62 <= n <= 70:
            label = "Choisir une épreuve"
        elif 71 <= n <= 80:
            label = links.get(n, "Défis")
        else:
            label = links[n]
        press(label)
        return changed(label)

    def back(self, n):
        if n in [1, 11, 12, 90]:
            if n == 12:
                self.p.go_back()
                self.wait()
            self.index()
        else:
            for _ in range(4):
                if "Toutes les rubriques" in self.body():
                    break
                self.p.go_back()
                self.wait(520)
            assert "Toutes les rubriques" in self.body()
            assert f"E{n:03}" in self.body()
        assert not self.errors, self.errors


def check_accounts(origin, roles, count):
    """Use separate browser API requests for the cross-account permission matrix."""
    with sync_playwright() as pw:
        api = pw.request.new_context(ignore_https_errors=True)

        def post(path, token="", expected=200, **fields):
            auth = {"Authorization": "Bearer " + token} if token else {}
            r = api.post(origin + "/api/" + path, headers=auth, data=fields)
            assert r.status == expected, (
                path,
                fields.get("action"),
                r.status,
                expected,
            )
            return r.json()

        def register(alias):
            return post(
                "accounts",
                action="register",
                alias=alias,
                secret=secrets.token_urlsafe(),
            )

        def school(token, action, expected=200, **fields):
            return post("community", token, expected, action=action, **fields)

        owner = register("Responsable")["token"]
        parent = register("Parent")["token"]
        learner = register("Apprenant")
        pupil = learner["token"]
        guest = register("Voisin")["token"]
        assert len(api.get(origin + "/api/lessons").json()["lessons"]) == count
        assert (
            api.get(
                origin + "/api/premium", headers={"Authorization": "Bearer " + pupil}
            ).status
            == 403
        )
        post("study", pupil, action="set", exam="BAC", series="F2")
        post(
            "study",
            pupil,
            action="result",
            kind="Exercices",
            subject="Électronique",
            score=2,
            total=3,
        )
        assert post("study", guest, action="get")["results"] == []
        password = secrets.token_urlsafe()
        new = post(
            "accounts",
            action="recover",
            alias="Apprenant",
            secret=password,
            code=learner["code"],
        )
        assert new["code"] != learner["code"]
        post("study", pupil, 401, action="get")
        pupil = post("accounts", action="login", alias="Apprenant", secret=password)[
            "token"
        ]
        profile = post("study", pupil, action="get")
        assert profile["series"] == "F2" and profile["results"][0]["score"] == 2
        code = school(pupil, "parentCode")["code"]
        link = school(parent, "linkParent", code=code)["children"][0]["id"]
        school(parent, "proposeGoal", id=link, target=6)
        school(guest, "answerGoal", 404, id=link, accept=True)
        school(pupil, "answerGoal", id=link, accept=True)
        assert school(parent, "summary")["goals"][0]["state"] == "accepted"
        school(pupil, "unlink", id=link)
        assert school(parent, "summary")["goals"] == []
        cid = school(owner, "createClass", name="Terminale", school="QA")["classes"][0][
            "id"
        ]
        code = school(owner, "classCode", id=cid, kind="student")["code"]
        member = school(pupil, "joinClass", code=code)["classes"][0]["members"][0]["id"]
        tid = school(
            owner,
            "publishTask",
            id=cid,
            category="exam",
            title="Tension",
            prompt="Quelle unité ?",
            due=0,
        )["selected"]
        school(guest, "taskView", 404, id=tid)
        paper = school(pupil, "submitPaper", id=tid, answer="Le volt")["papers"][0]
        school(pupil, "submitPaper", 409, id=tid, answer="V")
        grade = dict(id=paper["id"], score=20, note="Correct")
        school(pupil, "gradePaper", 403, **grade)
        school(owner, "gradePaper", **grade)
        assert school(pupil, "taskView", id=tid)["papers"][0]["score"] == 20
        school(owner, "removeMember", id=member)
        school(pupil, "taskView", 404, id=tid)
        assert school(owner, "taskView", id=tid)["papers"] == []
        ticket = post(
            "support",
            pupil,
            action="create",
            subject="Suivi",
            message="Question sur les épreuves",
        )["ticket"]
        post("support", owner, 401, action="queue")
        assert post("support", guest, action="list")["tickets"] == []
        post(
            "support",
            roles["SUPPORT"],
            action="reply",
            id=ticket["id"],
            reply="Réponse de recette",
        )
        assert post("support", pupil, action="list")["tickets"][0]["status"] == "closed"
        post("operations", owner, 401, action="get")
        post("operations", roles["REVIEWER"], 401, action="get")
        admin = roles["ADMIN"]
        state = post("operations", admin, action="get")
        assert state["accounts"] == 4
        assert (
            post(
                "operations",
                admin,
                action="configure",
                revision=0,
                policy=state["policy"],
            )["revision"]
            == 1
        )
        post(
            "operations",
            admin,
            409,
            action="configure",
            revision=0,
            policy=state["policy"],
        )
        post("operations", admin, action="revoke", id=learner["id"])
        post("study", pupil, 401, action="get")
        api.dispose()


# The server limits simultaneous password derivations. Serialize only initial
# issuance, leaving actual browser requests and validations in parallel.
_issuance = threading.Lock()


def suite(origin, roles, ids, folder, images, continuity=False):
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
        p = browser.new_page(
            viewport=dict(width=390, height=844), ignore_https_errors=True
        )

        def route(r):
            url = r.request.url
            if url.startswith((origin + "/", "blob:", "data:")):
                return r.continue_()
            if (
                images
                and url
                in {
                    "https://monexamen.vercel.app/documents/classes.json",
                    "https://monexamen.vercel.app/documents/index.json",
                }
                and "authorization" not in r.request.headers
            ):
                manifest = (images / url.rsplit("/", 1)[-1]).resolve()
                if manifest.is_relative_to(images) and manifest.is_file():
                    return r.fulfill(
                        path=manifest,
                        content_type="application/json",
                        headers={"Access-Control-Allow-Origin": origin},
                    )
            page = re.fullmatch(
                "https://monexamen[.]vercel[.]app/documents/([0-9a-f]{64}/[1-9][0-9]*[.]jpg)",
                url,
            )
            if images and page and "authorization" not in r.request.headers:
                candidate = (images / page.group(1)).resolve()
                if candidate.is_relative_to(images) and candidate.is_file():
                    return r.fulfill(
                        path=candidate,
                        content_type="image/jpeg",
                        headers={"Access-Control-Allow-Origin": origin},
                    )
            return r.abort()

        p.route("**/*", route)

        ctx = Browser(p, origin, "Compte" + str(ids[0]), roles)
        ctx.images = images
        with _issuance:
            ctx.prepare()
        ctx.enter()
        if continuity:
            ctx.continuity()
            print("Favori et note après rechargement OK")
            (folder / "continuite.txt").write_text(
                "E023 → E018 et E028 après redémarrage et reconnexion · OK\n"
            )
        for n in ids:
            try:
                s = ctx.open(n)
                assert EXPECTED[n - 1] in s, EXPECTED[n - 1]
                (folder / (str(n) + ".json")).write_text(json.dumps({"open": True}))
                try:
                    if n in [12, 90]:
                        p.screenshot(path=folder / f"E{n:03}.png")
                    action = ctx.act(n, s)
                    if n in [12, 90]:
                        action = "Documents de classe, retour, puis " + action
                except Exception as ex:
                    action = "KO"
                    print(
                        "ACTION",
                        n,
                        type(ex).__name__,
                        str(ex).partition("\n")[0][:132],
                        flush=True,
                    )
                ctx.back(n)
                (folder / (str(n) + ".json")).write_text(
                    json.dumps({"open": True, "action": action, "return": True})
                )
                print("RETURN", n, action, flush=True)
            except Exception as e:
                print(
                    "KO",
                    n,
                    type(e).__name__,
                    str(e).partition("\n")[0][:90],
                    flush=True,
                )
                raise
        browser.close()


def report(args, ids, meta):
    import csv

    successes = 0
    with (args.out / "registre.tsv").open("w", encoding="utf8") as f:
        w = csv.writer(f, delimiter="\t", lineterminator="\n")
        w.writerow(["ID", "Repère attendu", "Ouverture", "Action testée", "Retour"])
        for n in sorted(ids):
            path = args.out / f"{n}.json"
            result = json.loads(path.read_text()) if path.is_file() else {}
            action = result.get("action", "Non testé")
            ok = result.get("return", False)
            w.writerow(
                [
                    f"E{n:03}",
                    EXPECTED[n - 1],
                    "OK" if result.get("open") else "Non vérifiée",
                    action,
                    "OK" if ok else "Non vérifié",
                ]
            )
            successes += int(bool(ok and action != "KO"))
    meta.update(
        routes=len(ids),
        interactions=successes,
        continuity=args.continuity and (args.out / "continuite.txt").is_file(),
    )
    (args.out / "execution.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n"
    )
    print("Interactions et retours vérifiés", successes, "/", len(ids))
    if successes != len(ids) or (args.continuity and not meta["continuity"]):
        raise SystemExit(1)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", type=Path, default=ROOT / "public/app")
    ap.add_argument("--ids", default="")
    ap.add_argument("--base-only", action="store_true")
    ap.add_argument("--continuity", action="store_true")
    ap.add_argument("--images", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--jobs", type=int, default=2)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    ids = list(map(int, args.ids.split(","))) if args.ids else list(range(1, 151))
    if (
        not __debug__
        or not (1 <= args.jobs <= 5)
        or len(ids) != len(set(ids))
        or not all(1 <= n <= 150 for n in ids)
    ):
        ap.error("Paramètres de recette invalides.")
    if any(args.out.iterdir()):
        ap.error("Utilisez un nouveau dossier pour ne pas mélanger les résultats.")
    images = args.images.resolve() if args.images else None
    if images and not images.is_dir():
        ap.error("Dossier d’images introuvable.")
    if not shutil.which("chromium"):
        ap.error("Chromium est requis dans PATH.")
    meta = {
        "build": json.loads((args.build / "version.json").read_text()),
        "sha256": sha(args.build / "main.dart.js"),
        "localImages": bool(images),
        "viewport": "390 × 844",
    }
    with local(args.build.resolve(), images, args.base_only) as (
        origin,
        roles,
        count,
    ), ThreadPoolExecutor(max_workers=args.jobs) as pool:
        print("Leçons", count)
        check_accounts(origin, roles, count)
        print("Droits et persistance OK")
        futures = [
            pool.submit(
                suite,
                origin,
                roles,
                chunk,
                args.out,
                images,
                args.continuity and i == 0,
            )
            for i in range(args.jobs)
            if (chunk := ids[i :: args.jobs])
        ]
        meta.update(catalog=count, permissions=True)
        for f in futures:
            try:
                f.result()
            except Exception as exc:
                print("Arrêt du parcours", type(exc).__name__, str(exc)[:90])
    report(args, ids, meta)
    assert meta["sha256"] == sha(
        args.build / "main.dart.js"
    ), "Compilation modifiée pendant le test"
