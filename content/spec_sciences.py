"""Révisions originales sur trois repères des progressions ivoiriennes."""
import json
from pathlib import Path
from content.extension_dpfc import _build


def collection():
    groups = {g["id"]: g for g in json.loads(
        Path(__file__).with_name("dpfc").joinpath("progression.json").read_text(encoding="utf8"))}
    return [
        _build(groups["D16-P15-07"], 0, "Reconnaître une parabole à partir de son foyer",
               "Traduire une égalité de distances en équation cartésienne.",
               "Un point M(x, y) est aussi loin de F(2, 0) que de la droite verticale x = −2. Comment décrire sa trajectoire ?",
               "Une parabole est l’ensemble des points équidistants d’un point fixe F et d’une droite fixe ne contenant pas F. Pour une droite x = a, la distance de M à cette droite vaut |x − a|. Comme les distances sont positives ou nulles, on peut comparer leurs carrés sans ajouter de solution.",
               "Ici MF² = (x − 2)² + y². Le carré de la distance à la droite vaut (x + 2)². En développant puis en simplifiant, on obtient y² = 8x. Ainsi M(2, 4) convient car 16 = 8 × 2.",
               "Quel point appartient à la parabole d’équation y² = 8x ?", ["(8, −8)", "(1, 8)", "(−2, 4)"],
               "Pour (8, −8), les deux membres valent 64. Un point d’abscisse négative est impossible car y² est positif ou nul.",
               "Sur la parabole y² = 8x, quelle est la valeur de x pour y = 12 ?", "18", "8x = 144 donne x = 144 ÷ 8 = 18.",
               "Vérifier un point en substituant ses deux coordonnées dans l’équation."),
        _build(groups["D18-P04-05"], 0, "Lire la consommation d’une lampe sur une semaine",
               "Convertir les durées puis calculer une énergie en wattheures.",
               "Au foyer du collège, une lampe de 18 W reste allumée 2 h 30 par soir, du lundi au vendredi.",
               "La puissance indique le rythme de consommation. Pour une puissance constante, E = P × t. Avec P en watts et t en heures, E est en Wh. Il faut diviser les minutes par 60 pour les écrire en fraction d’heure. On divise les Wh par 1 000 pour obtenir des kWh.",
               "30 min valent 0,5 h. La lampe fonctionne donc 5 × 2,5 = 12,5 h. Elle consomme 18 × 12,5 = 225 Wh, soit 0,225 kWh.",
               "À durée identique, quelle lampe consomme la moitié de l’énergie d’une lampe de 18 W ?", ["9 W", "16 W", "36 W"],
               "À durée égale, diviser la puissance par deux divise l’énergie par deux.",
               "Combien de Wh consomme une lampe de 12 W en 1 h 45 ? Écris le nombre seul.", "21",
               "45 min = 0,75 h. On calcule 12 × 1,75 = 21 Wh.",
               "Le watt mesure la puissance. Le wattheure mesure une énergie."),
        _build(groups["D19-P05-03"], 0, "Interpréter un tableau de rétention d’eau",
               "Comparer deux sols à partir de mesures réalisées dans les mêmes conditions.",
               "Deux colonnes contiennent la même masse de sol sec. Pour 100 mL apportés, 78 mL sortent de A et 54 mL de B après une heure.",
               "Si l’évaporation et les pertes sont négligeables, le volume encore présent est la différence entre le volume versé et le volume recueilli. Pour comparer les sols, on fixe aussi la durée, le tassement et la géométrie des colonnes. Toute l’eau retenue n’est pas nécessairement accessible aux racines.",
               "A retient 100 − 78 = 22 mL et B retient 100 − 54 = 46 mL à cet instant. On ne peut pas conclure que B donne toujours la meilleure croissance.",
               "Chaque sol sec reçoit 100 mL d’eau. Après une heure, 78 mL sortent de A et 54 mL de B. En l’absence d’autres pertes, quelle affirmation est justifiée ?", ["B retient davantage d’eau après une heure", "A est stérile", "B fournit tous les sels minéraux"],
               "Seuls les volumes d’eau ont été mesurés. La fertilité dépend aussi d’autres caractéristiques.",
               "Sur 100 mL versés par sol sec, A laisse sortir 78 mL et B 54 mL en une heure. Sans autre perte, combien de mL de plus B retient-il à cet instant ? Écris le nombre seul.", "24",
               "La différence recherchée est 46 − 22 = 24 mL.",
               "Distinguer une observation mesurée d’une conclusion sur la fertilité."),
    ]
