"""Rapprochement thématique des ateliers. Aucune décision de publication.

Chaque règle cible un titre ou une famille d'exercices paramétrés du générateur.
Les numéros désignent les pages PDF physiques. « direct » exige la couverture de
toutes les séries déclarées. « partiel » signale aussi un simple prérequis.
"""
import json
from pathlib import Path

_INDEX = Path(__file__).resolve().parents[1] / "content/dpfc/progression.json"
_PAGES = {(r["source"], r["page"]): r for r in json.loads(_INDEX.read_text("utf-8"))}
_PC3 = ("https://dpfc-ci.net/wp-content/uploads//dpfc_fichiers/Programmes/"
        "prg_secondaire/Physique_Chimie/PHYSIQUE-CHIMIE_3eme.pdf")
_MATH_A = "https://dpfc-ci.net/dpfc/programmes/maths/{}.%20Prog%20%C3%89duct%20MATHS%20T{}%20CND%200923.pdf"
_PC_T = ("https://dpfc-ci.net/wp-content/uploads/dpfc_fichiers/2019-2020/"
         "programmes%20secondaires%202e%20cycle/pc/Programme%20Educatif%20-%20Terminale%20{}.pdf")
_MATH_CD = "https://dpfc-ci.net/dpfc/programmes/maths/{}.%20Prog%20Educt%20maths%20T{}%20CND%200923.pdf"
_TICE = "https://dpfc-ci.net/wp-content/uploads/dpfc_fichiers/2017-2018/Programmes/TICE/programme-TICE.pdf"
_PC = "Physique-Chimie"
_MATH = "Mathématiques"
_SVT = "Sciences de la Vie et de la Terre"
_HG = "Histoire-Géographie"
_RULES = {}


def _pages(doc, *numbers):
    return tuple((_PAGES[doc, n]["scope"].removeprefix("Tle "), _PAGES[doc, n]["url"])
                 for n in numbers)


def _third(page):
    return (("3e", f"{_PC3}#page={page}"),)


def _physics(c, d):
    return tuple((s, f"{_PC_T.format(s)}#page={n}") for s, n in [("C", c), ("D", d)] if n)


def _maths(c, d, a1=None, a2=None):
    entries = [("A1", a1, _MATH_A), ("A2", a2, _MATH_A), ("C", c, _MATH_CD), ("D", d, _MATH_CD)]
    return tuple((s, f"{url.format(i, s)}#page={n}") for i, (s, n, url) in enumerate(entries, 11) if n)


def _rule(subject, pages, reason, *titles, support=False):
    level = "BEPC" if pages[0][0] == "3e" else "BAC"
    for title in titles:
        key = level, subject, title
        if key in _RULES:
            raise ValueError(f"Règle en double pour {key}")
        _RULES[key] = pages, reason, support


# Troisième. Le guide détaille plusieurs capacités que la progression résume.
_p3 = _pages("D18", 4)
_m3 = _pages("D16", 5)
_rule(_PC, _p3, "Masse et poids d’un corps, relation P = mg.",
      "Masse et poids", "Masse et poids sur deux astres", "Pesanteur")
_rule(_PC, _p3, "Mise à niveau, conversion des unités de masse.",
      "Conversions de kg en g", "Conversions de g en mg")
_rule(_PC, _p3, "Équilibre d’un solide soumis à deux forces.", "Équilibre sous deux forces")
_rule(_PC, _p3, "Travail et puissance mécaniques.", "Travail et puissance de levage", "Le poids dans un escalier")
_rule(_PC, _p3, "Énergie mécanique et énergie cinétique.", "Énergie d’un objet en chute")
_rule(_PC, _third(11), "Rappel de vitesse avant le calcul de l’énergie cinétique d’un solide.",
      "Vitesse", support=True)
_rule(_PC, _third(7), "Conversion de longueurs avant la détermination de la distance focale d’une lentille.",
      "Conversions de cm en mm", "Conversions de km en m", support=True)
_rule(_PC, _p3, "Électrolyse de l’eau.", "Décomposer l’eau")
_rule(_PC, _p3, "Lentilles et formation d’images.", "Former une image nette", "Optique", "Loupe et lentilles")
_rule(_PC, _third(7), "Propagation de la lumière en amont de la construction de l’image par une lentille convergente.",
      "Lumière", support=True)
_rule(_PC, _p3, "Oxydation et réduction des oxydes.", "Suivre les atomes d’oxygène")
_rule(_PC, _p3, "Solutions acides, basiques et neutres.", "Se repérer sur l’échelle du pH")
_rule(_PC, _p3, "Puissance et énergie électriques.", "Énergie électrique")
_rule(_PC, _p3, "Mesure de la tension et étude du conducteur ohmique.", "Explorer un circuit électrique", "Loi d’Ohm")
_rule(_PC, _third(9), "Masse volumique et mesure du volume.",
      "Volume", "Identifier une matière par immersion")
_rule(_PC, _third(22), "Forces et poussée d’Archimède.", "Pourquoi un objet flotte-t-il ?")
_rule(_PC, _third(28), "Association en série des conducteurs ohmiques.", "Circuit")
_rule(_PC, _third(15), "Effet de la dilution sur le pH.", "Dilution")
_rule(_MATH, _m3, "Calcul littéral.", "Distributivité", "Développer ou factoriser une expression")
_rule(_MATH, _m3, "Triangle rectangle et théorème de Pythagore.", "Pythagore", "Mesurer la diagonale d’un rectangle")
_rule(_MATH, _m3, "Théorème de Thalès dans le triangle.", "Construire une réduction avec Thalès")
_rule(_MATH, _m3, "Racines carrées.", "Lever le piège du carré sous la racine")
_rule(_MATH, _m3, "Coordonnées d’un vecteur.", "Retrouver un déplacement dans le plan")
_rule(_HG, _pages("D15", 8), "Indépendance de la Côte d’Ivoire.", "Situer les étapes de l’indépendance ivoirienne")
_rule(_HG, _pages("D15", 9), "Secteurs de l’économie ivoirienne.", "Suivre le cacao du champ au port")
_rule(_SVT, _pages("D19", 5), "Aliments et digestion.", "Calculer un apport énergétique", "Suivre les aliments dans le tube digestif")
_rule(_SVT, _pages("D19", 5), "Circulation sanguine.", "Retrouver le sens du courant sanguin")
_rule(_SVT, _pages("D19", 5), "Dégradation et protection des sols.", "Comparer l’érosion de deux parcelles")

_rule("Informatique", (("3e", _TICE + "#page=38"),),
      "TICE, compétence 1. Identifier les avantages d’un réseau local et une ressource partagée. "
      "Une manipulation reste nécessaire pour vérifier la mise en partage.",
      "Partager une imprimante sur un réseau local")

# Terminale. Ne jamais assimiler A, E ou une filière technique à une autre série.
_rule(_PC, _physics(7, 7), "Exploiter les équations horaires et les composantes de l’accélération.",
      "Lire une équation horaire", "Vitesse constante, accélération non nulle")
_rule(_PC, _physics(8, 8), "Appliquer le théorème du centre d’inertie.", "Prévoir le mouvement d’un mobile")
_rule(_PC, _physics(7, 7), "Rappel de vitesse avant l’utilisation de l’équation horaire d’un mouvement rectiligne uniforme.",
      "Vitesse", support=True)
_rule(_PC, _physics(9, 8), "Le poids prépare l’étude des équations horaires en champ de pesanteur uniforme.",
      "Pesanteur", support=True)
_rule(_PC, _physics(8, None), "Appliquer la loi d’attraction gravitationnelle.", "Prédire l’attraction gravitationnelle")
_rule(_PC, _physics(16, 14), "Période et fréquence préparent le calcul de la fréquence propre d’un circuit LC.",
      "Mesurer une période", "Conversions de ms en µs", support=True)
_rule(_PC, _physics(12, 11), "Étudier le mouvement d’une particule chargée en champ magnétique uniforme.",
      "Orienter une force magnétique")
_rule(_PC, _physics(14, 12), "Déterminer la tension aux bornes d’une bobine et l’énergie emmagasinée.",
      "Bobine", "Auto-induction", "Comprendre l’auto-induction")
_rule(_PC, _physics(15, 13), "Étudier les montages dérivateur et intégrateur.", "Intégrateur", "Distinguer intégrateur et dérivateur")
_rule(_PC, _physics(19, 17), "Déterminer la puissance moyenne et le facteur de puissance.", "Calculer la puissance active")
_rule(_PC, _physics(19, 17), "Rappel de puissance constante avant le calcul de la puissance moyenne en alternatif.",
      "Énergie électrique", support=True)
_rule(_PC, _physics(17, 15), "Rappel sur les résistances avant le calcul de l’impédance d’un circuit RLC série.",
      "Circuit", support=True)
_rule(_PC, _physics(21, None), "Relier l’énergie du photon à la fréquence du rayonnement.", "Relier couleur et énergie")
_rule(_PC, _physics(22, 19), "La célérité dans le vide intervient dans le calcul de l’énergie de liaison par défaut de masse.",
      "Lumière", support=True)
_rule(_PC, _physics(22, 18), "Appliquer la décroissance radioactive et conserver les nombres de masse et de charge.",
      "Noyaux", "Équilibrer une réaction nucléaire")
_rule(_PC, _physics(25, 22), "Identifier les acides carboxyliques et leurs dérivés.", "Reconnaître les fonctions organiques")
_rule(_PC, _physics(27, 24), "Déterminer le pH et classer les solutions selon leur pH.", "Du pH à la concentration", "Dilution")
_rule(_PC, _physics(7, 7), "Conversion de distances avant l’utilisation des équations horaires.",
      "Conversions de km en m", "Conversions de cm en mm", support=True)
_rule(_PC, _physics(17, 15), "Conversions électriques préparatoires au calcul de l’impédance Z = U/I.",
      "Conversions de mV en µV", "Conversions de mA en µA", support=True)
_rule(_PC, _physics(27, 24), "Conversion préalable à la détermination de la concentration massique d’une espèce en solution.",
      "Conversions de mL en µL", "Conversions de g en mg", "Conversions de kg en g", support=True)
_rule(_PC, _physics(27, 24), "Rappel du rapport masse/volume. Distinguer la masse volumique du solide et la concentration massique du soluté.",
      "Volume", support=True)
_rule(_MATH, _maths(11, 11, 10, 10), "Limites de fonctions rationnelles et asymptotes horizontales.",
      "Prévoir une asymptote horizontale", "Limite")
_rule(_MATH, _maths(11, 11), "Limites et continuité.", "Combler un point manquant par continuité")
_rule(_MATH, _maths(13, 14, 9, 9), "Déterminer la dérivée d’un polynôme et interpréter le nombre dérivé.",
      "Calculer la pente d’une tangente")
_rule(_MATH, _maths(18, 19, 11), "Calculer une intégrale à partir d’une primitive.", "Passer d’une primitive à une intégrale")
_rule(_MATH, _maths(22, 23), "Probabilité conditionnelle, arbre pondéré et épreuves de Bernoulli.",
      "Construire un arbre pondéré", "Compter les succès indépendants", "Choisir le bon dénominateur après un tirage")
_rule(_MATH, _maths(22, 23, 17, 15), "Rappel de dénombrement pour calculer la probabilité d’un événement dans une urne.",
      "Dénombrement", "Trois boules, deux modes de tirage", support=True)
_rule(_MATH, _maths(24, None), "Construire le barycentre de deux points pondérés.", "Placer le barycentre de deux points")
_rule(_MATH, _maths(10, 10), "Identifier l’affixe d’un point et son image dans le plan.", "Lire un nombre complexe dans le plan")
_rule(_MATH, _pages("D16", 13, 14, 15, 17), "Suites numériques.", "Reconnaître une croissance géométrique")
_rule(_MATH, _maths(13, 14, 9, 9), "Rappel de calcul littéral avant l’étude des dérivées et variations de fonctions.",
      "Distributivité", support=True)
_rule(_MATH, _maths(10, 10), "Rappel de distance dans le plan pour déterminer le module d’un nombre complexe.",
      "Pythagore", support=True)


def _match(row):
    doc = row["content"]
    title = doc["title"].partition(" · ")[0]
    rule = _RULES.get((doc["level"], doc["subject"], title))
    series = list(dict.fromkeys(row["series"]))
    refs = {}
    if rule:
        pages, reason, support = rule
        refs = {s: url for s, url in pages if (s in series if series else s == "3e")}
    if not refs:
        reason = "Aucun rapprochement documenté pour cette matière, ce niveau et ces séries."
        if doc["level"] == "BEPC" and title in ("Bobine", "Limite"):
            reason = "Notion repérée en terminale, à revoir avant diffusion en troisième."
        elif doc["level"] == "BEPC" and title == "Décoder un nombre binaire":
            reason = ("TICE, guide de 6e p. 13. Le caractère binaire des données y est évoqué. "
                      "La conversion en base dix en 3e n’est pas établie.")
        elif series == ["GC2"]:
            reason = "Le filtre GC2 ne suffit pas à établir une série officielle. Aucune équivalence avec G2 ou F4."
        elif series == ["F"]:
            reason = "Le filtre transversal F ne permet pas d’attribuer une compétence aux séries F1 à F4."
        elif series and set(series) <= {"B", "F1", "F2", "F3", "F4", "G1", "G2"}:
            reason = (f"{doc['subject']} en {', '.join(series)}. L’annuaire METFPA 2022–2023, p. 17, "
                      "documente la série. Le référentiel de spécialité reste à identifier.")
        return dict(status="non_repere", topic=reason, tracks=[], urls=[])
    missing = [s for s in series if s not in refs]
    if missing:
        reason += " Séries sans correspondance établie ici — " + ", ".join(missing) + "."
    return dict(status="partiel" if support or missing else "direct", topic=reason,
                tracks=[s for s in refs if s != "3e"], urls=list(refs.values()))


def audit(rows):
    """Index par identifiant, sans écriture ni attribution de visa."""
    if isinstance(rows, dict):
        rows = rows["lessons"]
    result = {}
    for row in rows:
        key = row["id"]
        if key in result:
            raise ValueError(f"Atelier en double {key}")
        result[key] = _match(row)
    return result
