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
_PC = "Physique-Chimie"
_MATH = "Mathématiques"
_SVT = "Sciences de la Vie et de la Terre"
_HG = "Histoire-Géographie"
_RULES = {}


def _pages(doc, *numbers):
    return tuple((_PAGES[doc, n]["scope"].removeprefix("Tle "), _PAGES[doc, n]["url"])
                 for n in numbers)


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
_rule(_PC, _p3, "La vitesse intervient dans l’énergie cinétique. Le calcul d’une vitesse moyenne est un rappel.",
      "Vitesse", support=True)
_rule(_PC, _p3, "Conversion de longueurs utile aux distances focales, hors objectif propre des lentilles.",
      "Conversions de cm en mm", "Conversions de km en m", support=True)
_rule(_PC, _p3, "Électrolyse de l’eau.", "Décomposer l’eau")
_rule(_PC, _p3, "Lentilles et formation d’images.", "Former une image nette", "Optique", "Loupe et lentilles")
_rule(_PC, _p3, "La mise à niveau porte sur la propagation rectiligne, sans calcul explicite du temps de vol.",
      "Lumière", support=True)
_rule(_PC, _p3, "Oxydation et réduction des oxydes.", "Suivre les atomes d’oxygène")
_rule(_PC, _p3, "Solutions acides, basiques et neutres.", "Se repérer sur l’échelle du pH")
_rule(_PC, _p3, "Puissance et énergie électriques.", "Énergie électrique")
_rule(_PC, _p3, "Mesure de la tension et étude du conducteur ohmique.", "Explorer un circuit électrique", "Loi d’Ohm")
_rule(_PC, (("3e", _PC3+"#page=9"),), "Masse volumique et mesure du volume.",
      "Volume", "Identifier une matière par immersion")
_rule(_PC, (("3e", _PC3+"#page=22"),), "Forces et poussée d’Archimède.", "Pourquoi un objet flotte-t-il ?")
_rule(_PC, (("3e", _PC3+"#page=28"),), "Association en série des conducteurs ohmiques.", "Circuit")
_rule(_PC, (("3e", _PC3+"#page=15"),), "Effet de la dilution sur le pH.", "Dilution")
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

# Terminale. Ne jamais assimiler A, E ou une filière technique à une autre série.
_pc = _pages("D18", 10, 11)
_c = _pages("D18", 10)
_rule(_PC, _pc, "Cinématique du point et mouvement du centre d’inertie.",
      "Lire une équation horaire", "Prévoir le mouvement d’un mobile", "Vitesse constante, accélération non nulle")
_rule(_PC, _pc, "Rappel de vitesse moyenne pour la cinématique du point.", "Vitesse", support=True)
_rule(_PC, _pc, "Le poids est un prérequis aux mouvements dans un champ uniforme de pesanteur.", "Pesanteur", support=True)
_rule(_PC, _c, "Interaction gravitationnelle.", "Prédire l’attraction gravitationnelle")
_rule(_PC, _pc, "Période et fréquence préparent l’étude des oscillations.", "Mesurer une période", support=True)
_rule(_PC, _pc, "Particule chargée dans un champ magnétique.", "Orienter une force magnétique")
_rule(_PC, _pc, "Auto-induction et énergie magnétique.", "Bobine", "Auto-induction", "Comprendre l’auto-induction")
_rule(_PC, _pc, "Montages dérivateur et intégrateur.", "Intégrateur", "Distinguer intégrateur et dérivateur")
_rule(_PC, _pc, "Puissance en courant alternatif.", "Calculer la puissance active")
_rule(_PC, _pc, "La puissance constante est un rappel avant la puissance en courant alternatif.", "Énergie électrique", support=True)
_rule(_PC, _pc, "L’association résistive est un rappel avant les circuits RLC série.", "Circuit", support=True)
_rule(_PC, _c, "Modèle corpusculaire de la lumière.", "Relier couleur et énergie")
_rule(_PC, _c, "La célérité est un rappel avant le modèle ondulatoire de la lumière.", "Lumière", support=True)
_rule(_PC, _pc, "Réactions nucléaires spontanées.", "Noyaux", "Équilibrer une réaction nucléaire")
_rule(_PC, _pc, "Alcools et acides carboxyliques.", "Reconnaître les fonctions organiques")
_rule(_PC, _pc, "Solutions aqueuses et pH.", "Du pH à la concentration", "Dilution")
_rule(_PC, _pc, "Conversions de temps et distance préparatoires à la cinématique.",
      "Conversions de km en m", "Conversions de cm en mm", "Conversions de ms en µs", support=True)
_rule(_PC, _pc, "Conversions électriques préparatoires aux mesures en circuit.",
      "Conversions de mV en µV", "Conversions de mA en µA", support=True)
_rule(_PC, _pc, "Conversions de volume préparatoires aux dosages.", "Conversions de mL en µL", support=True)
_math = _pages("D16", 15, 17)
_all = _pages("D16", 13, 14, 15, 17)
_asymptote = tuple((s, _MATH_A.format(i, s)+"#page=10") for i, s in [(11, "A1"), (12, "A2")])
_rule(_MATH, _asymptote + _math, "Limites de fonctions rationnelles et asymptotes horizontales.",
      "Prévoir une asymptote horizontale", "Limite")
_rule(_MATH, _math, "Limites et continuité.", "Combler un point manquant par continuité")
_rule(_MATH, _math, "Dérivabilité et étude de fonctions.", "Calculer la pente d’une tangente")
_rule(_MATH, _pages("D16", 13, 15, 17), "Primitives et calcul intégral.", "Passer d’une primitive à une intégrale")
_rule(_MATH, _pages("D16", 16, 17), "Probabilité conditionnelle et variable aléatoire.",
      "Construire un arbre pondéré", "Compter les succès indépendants", "Choisir le bon dénominateur après un tirage")
_rule(_MATH, _pages("D16", 13, 14, 16, 17), "Les tirages équiprobables préparent les calculs de probabilités.",
      "Dénombrement", "Trois boules, deux modes de tirage", support=True)
_rule(_MATH, _pages("D16", 15), "Barycentre.", "Placer le barycentre de deux points")
_rule(_MATH, _pages("D16", 16, 17), "Nombres complexes et géométrie du plan.", "Lire un nombre complexe dans le plan")
_rule(_MATH, _all, "Suites numériques.", "Reconnaître une croissance géométrique")
_rule(_MATH, _all, "Rappel de calcul littéral préalable à l’étude de fonctions.", "Distributivité", support=True)
_rule(_MATH, _pages("D16", 16, 17), "Rappel de distance dans le plan avant la géométrie complexe.", "Pythagore", support=True)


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
