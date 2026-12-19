"""Entraînements techniques originaux. Références théoriques consultées dans College Physics 2e."""

from tech_lessons import lesson


_BASE = "https://openstax.org/books/college-physics-2e/pages/"
_SUBJECT = {"F2": "Électronique", "F3": "Électrotechnique", "F": "Technologie"}


def _unit(series, chapter, *args):
    title, skill, *content = args
    row = lesson(series, _SUBJECT[series], title, skill, _BASE + chapter, *content)
    if series == "F":
        row["ref"]["scope"] = "BAC F · Appui transversal"
        row["content"]["source"] = "BAC F · Appui transversal · OpenStax, College Physics 2e"
    return row


def collection():
    return [
        _unit(
            "F2", "19-6-capacitors-in-series-and-parallel",
            "Choisir une association de condensateurs",
            "Calculer une capacité équivalente et justifier le choix du montage.",
            "Un module électronique de simulation exige 4 µF. Les condensateurs disponibles valent 6 µF et 12 µF.",
            "En parallèle, les armatures reliées aux mêmes bornes subissent la même tension. Les charges s’ajoutent, donc C = C₁ + C₂. En série, si le point intermédiaire reste isolé et initialement neutre, les charges ont même valeur absolue. Les tensions s’ajoutent et 1/C = 1/C₁ + 1/C₂. Dans ce second cas, la capacité équivalente est inférieure à la plus petite des deux.",
            "En parallèle, 6 + 12 = 18 µF. En série, C = 6 × 12 / (6 + 12) = 4 µF. Le montage série atteint la cible. Sous 3 V, la charge commune vaut 4 µF × 3 V = 12 µC. Les tensions valent 2 V et 1 V, soit 3 V en tout.",
            "Deux condensateurs identiques de 10 µF sont en série. Quelle capacité obtient-on ?",
            ["5 µF", "20 µF", "10 µF"],
            "1/C = 1/10 + 1/10 = 1/5 en unités inverses de µF. Une valeur de 20 µF correspondrait au parallèle.",
            "Deux condensateurs en parallèle valent 15 µF et 22 µF. Quelle est leur capacité totale en µF, sans unité ?",
            37, "Les deux branches sont à la même tension, donc les capacités s’ajoutent. 15 + 22 = 37 µF.",
            "En série, vérifie que C est plus petite que chaque capacité. En parallèle, vérifie qu’elle est plus grande.",
        ),
        _unit(
            "F2", "19-7-energy-stored-in-capacitors",
            "Évaluer la réserve d’énergie d’un condensateur",
            "Calculer l’énergie disponible entre deux tensions de fonctionnement.",
            "Un capteur cesse de fonctionner dès que la tension de sa réserve passe sous 3 V. Au départ, elle vaut 5 V.",
            "Un condensateur idéal de capacité C sous une tension U emmagasine E = ½CU². Avec C en farads et U en volts, E s’exprime en joules. Pour descendre de U₁ à U₂, on retire deux énergies. La différence vaut ½C(U₁² − U₂²). La tension résiduelle correspond à une énergie encore stockée mais inutilisable par ce capteur.",
            "Pour 1 000 µF, C = 0,001 F. À 5 V, E₁ = 0,0125 J. À 3 V, E₂ = 0,0045 J. Le module peut recevoir au mieux 8 mJ. Pour une consommation constante de 4 mW, cela donne 8 / 4 = 2 s sans pertes.",
            "À capacité constante, comment varie l’énergie stockée si la tension double ?",
            ["Elle quadruple", "Elle double", "Elle reste identique"],
            "Remplacer U par 2U multiplie U² par 4. La charge, elle, double seulement.",
            "Un condensateur idéal de 2 000 µF est chargé à 3 V. Donne l’énergie en mJ, sans unité.",
            9, "½ × 0,002 × 3² = 0,009 J, soit 9 mJ.",
            "Pour connaître l’énergie utilisable, soustrais les énergies aux deux seuils avant de calculer une autonomie.",
        ),
        _unit(
            "F2", "21-4-dc-voltmeters-and-ammeters",
            "Détecter une erreur de mesure due au voltmètre",
            "Prévoir la tension affichée lorsque le voltmètre charge la sortie d’un capteur.",
            "Un capteur équivaut à une source idéale de 6 V en série avec 10 kΩ. Une simulation affiche une tension plus faible dès qu’on ajoute le voltmètre.",
            "Un voltmètre se modélise par une résistance d’entrée Rᵥ en parallèle avec les bornes observées. Sur la sortie à vide d’un générateur de tension E et de résistance interne r, l’instrument ferme un circuit. Il absorbe I = E/(r + Rᵥ). La lecture U = RᵥI est donc inférieure à E si r est positive. Plus Rᵥ est grande devant r, plus la perturbation diminue.",
            "Avec Rᵥ = 20 kΩ, I = 6 / 30 000 = 0,2 mA. La lecture vaut 20 000 × 0,0002 = 4 V. Les 2 V restants apparaissent aux bornes de la résistance interne. L’écart relatif à la tension à vide vaut 2 / 6, soit environ 33 %.",
            "Quelle résistance d’entrée perturbe le moins la tension à vide de ce capteur de résistance interne 10 kΩ ?",
            ["10 MΩ", "10 kΩ", "1 kΩ"],
            "Avec 10 MΩ, le courant demandé est le plus faible. La chute de tension interne devient très petite.",
            "Une source de 12 V de résistance interne 2 kΩ est reliée uniquement à un voltmètre de 6 kΩ. Quelle tension en V indique-t-il, sans unité ?",
            9, "U = 12 × 6 / (2 + 6) = 9 V. Les résistances peuvent rester en kΩ dans le rapport.",
            "Dans une simulation de mesure, inclure l’instrument dans le schéma équivalent avant de comparer lecture et valeur à vide.",
        ),
        _unit(
            "F3", "22-7-magnetic-force-on-a-current-carrying-conductor",
            "Prévoir l’effort magnétique sur un conducteur droit",
            "Distinguer longueur active et longueur totale dans le calcul de la force de Laplace.",
            "Sur le schéma d’un actionneur, seuls 8 cm d’un conducteur de 20 cm traversent le champ magnétique uniforme.",
            "Pour un segment droit parcouru par un courant I, l’intensité de la force vaut F = BIL sin θ. L est la longueur dans le champ et θ l’angle entre le courant et le champ. Avec B en teslas, I en ampères et L en mètres, la force s’exprime en newtons. Elle est perpendiculaire au courant et au champ quand elle est non nulle.",
            "Le segment actif mesure 0,08 m. Pour B = 0,5 T et I = 3 A perpendiculaire au champ, F = 0,5 × 3 × 0,08 = 0,12 N. Si l’angle devient 30°, le sinus vaut 0,5 et la force tombe à 0,06 N.",
            "Quel changement annule l’effort sur le segment sans couper le courant ni supprimer le champ ?",
            ["Aligner le conducteur sur le champ", "Inverser le courant", "Doubler la longueur active"],
            "L’alignement donne un sinus nul. Inverser le courant inverse le sens de la force sans réduire son intensité.",
            "Un segment de 0,4 m parcouru par 5 A est perpendiculaire à un champ de 0,2 T. Donne la force en mN, sans unité.",
            400, "F = 0,2 × 5 × 0,4 = 0,4 N. Un newton vaut 1 000 mN.",
            "Repère la partie du conducteur plongée dans le champ, convertis sa longueur puis examine son orientation.",
        ),
        _unit(
            "F3", "22-9-magnetic-fields-produced-by-currents-amperes-law",
            "Estimer le champ au cœur d’un solénoïde long",
            "Relier le champ axial au nombre de spires par mètre et au courant.",
            "Deux bobines à air ont le même nombre de spires et le même courant. Leurs longueurs sont différentes.",
            "Un solénoïde long devant son diamètre produit, loin de ses extrémités, un champ presque uniforme. Pour une bobine à air, B ≈ μ₀NI/L, avec μ₀ ≈ 4π × 10⁻⁷ T·m/A. Le quotient N/L compte les spires par mètre. La formule ne décrit ni le bord de la bobine ni un noyau ferromagnétique saturé.",
            "Pour N = 600, L = 0,30 m et I = 0,5 A, la densité vaut 2 000 spires/m. Ainsi B ≈ 4π × 10⁻⁷ × 2 000 × 0,5 = 1,26 × 10⁻³ T, soit 1,26 mT.",
            "On double la longueur d’une bobine longue à air en conservant son courant et ses 600 spires. Que devient le champ au centre ?",
            ["Il est divisé par deux", "Il double", "Il ne change pas"],
            "Le nombre de spires par mètre est divisé par deux. Le champ est proportionnel à cette densité.",
            "Un solénoïde porte 480 spires sur 24 cm. Combien de spires par mètre possède-t-il ? Écris un entier.",
            2000, "L = 0,24 m. La densité est 480 / 0,24 = 2 000 spires/m.",
            "Le nombre total de tours ne suffit pas pour comparer deux bobines. Calcule d’abord N/L.",
        ),
        _unit(
            "F3", "23-10-rl-circuits",
            "Lire le temps de réponse d’une bobine de relais",
            "Exploiter la constante de temps d’un circuit série RL soumis à un échelon.",
            "Le modèle d’un relais associe une inductance de 120 mH à une résistance totale de 30 Ω. La source continue passe de 0 à 6 V.",
            "L’inductance s’oppose aux variations du courant. Lorsque le courant initial est nul, i(t) = (U/R)(1 − exp(−t/τ)), avec τ = L/R. Compte toutes les résistances en série, y compris celle du bobinage. Après une constante de temps le courant atteint environ 63 % de sa limite. Après cinq, il dépasse 99 %.",
            "L = 0,120 H, donc τ = 0,120 / 30 = 0,004 s = 4 ms. Le courant final est 6 / 30 = 0,2 A. À 4 ms, i ≈ 0,632 × 0,2 = 0,126 A. À 20 ms, il approche 0,199 A.",
            "Si l’inductance double à tension et résistance constantes, que devient la réponse ?",
            ["Le temps caractéristique double et le courant final reste identique", "Le courant final double", "Le courant final devient nul"],
            "τ dépend de L tandis que la limite U/R ne dépend que de la tension et de la résistance.",
            "Une inductance de 200 mH est en série avec une résistance totale de 40 Ω. Donne τ en ms, sans unité.",
            5, "τ = 0,200 / 40 = 0,005 s = 5 ms.",
            "La durée du régime transitoire et la valeur finale se calculent séparément.",
        ),
        _unit(
            "F", "5-1-friction",
            "Prévoir le seuil de glissement d’une caisse",
            "Distinguer le frottement au repos du frottement en mouvement sur un plan horizontal.",
            "Une caisse de 20 kg repose sur un sol horizontal. On modélise une traction horizontale progressivement croissante.",
            "La réaction normale N compense ici le poids, donc N = mg. Tant que la caisse reste immobile, la force de frottement s’ajuste pour équilibrer la traction, jusqu’à la limite μₛN. Quand la caisse glisse, le modèle de frottement dynamique donne f = μdN, opposée au glissement. Les coefficients dépendent des surfaces en contact.",
            "Avec g = 10 N/kg, N = 200 N. Pour μₛ = 0,4, la limite est 80 N. Une traction de 50 N est compensée par 50 N de frottement. Une traction de 90 N provoque le glissement. Si μd = 0,3, le frottement devient 60 N et la résultante horizontale vaut 30 N.",
            "La limite de frottement statique est de 80 N. Pour une traction horizontale de 25 N sur une caisse immobile, que vaut le frottement ?",
            ["25 N", "80 N", "0 N"],
            "Le frottement équilibre exactement les 25 N demandés. La valeur de 80 N est seulement la limite.",
            "Sur un plan horizontal, la réaction normale vaut 300 N et le coefficient statique 0,25. Donne le seuil de frottement en N, sans unité.",
            75, "Le maximum statique vaut 0,25 × 300 = 75 N.",
            "Commence par déterminer si l’objet glisse. À l’arrêt, ne confonds pas la force effective avec son maximum.",
        ),
        _unit(
            "F", "14-5-conduction",
            "Comparer deux épaisseurs d’isolant",
            "Estimer la puissance thermique qui traverse une paroi plane en régime permanent.",
            "Une enceinte perd de la chaleur à travers une plaque homogène. Les températures de ses deux faces sont maintenues constantes.",
            "Pour une plaque plane sans pertes latérales, la puissance thermique transmise vaut Φ = λSΔT/e. La conductivité λ s’exprime en W/(m·K), la surface S en m² et l’épaisseur e en m. La différence entre températures des faces a la même valeur numérique en kelvins et en degrés Celsius. L’énergie transférée pendant une durée t est Φt.",
            "Une plaque de 2 m² présente une conductivité de 0,04 W/(m·K), une épaisseur de 4 cm et un écart de 15 °C. On obtient Φ = 0,04 × 2 × 15 / 0,04 = 30 W. En 60 s, l’énergie perdue vaut 1 800 J.",
            "Que devient la puissance transmise si l’épaisseur double et que les autres paramètres restent constants ?",
            ["Elle est divisée par deux", "Elle double", "Elle quadruple"],
            "L’épaisseur figure au dénominateur. Une épaisseur de 8 cm au lieu de 4 cm ramène ici la perte à 15 W.",
            "Pour une paroi de 1 m², λ = 0,05 W/(m·K), e = 5 cm et ΔT = 20 K. Quelle puissance en W traverse la paroi, sans unité ?",
            20, "Avec e = 0,05 m, Φ = 0,05 × 1 × 20 / 0,05 = 20 W.",
            "Convertis les épaisseurs en mètres. Distingue le débit d’énergie en watts de l’énergie totale en joules.",
        ),
        _unit(
            "F", "9-5-simple-machines",
            "Déterminer l’avantage mécanique d’un levier",
            "Choisir le bras de levier nécessaire pour équilibrer une charge.",
            "Une maquette de levier repose sur un pivot sans frottement. La charge et l’effort sont de part et d’autre du pivot.",
            "Un bras de levier est la distance perpendiculaire entre le pivot et la droite d’action de la force. Pour un levier de poids négligeable en équilibre, les moments opposés se compensent. Ainsi Fentrée × dentrée = Fcharge × dcharge. L’avantage mécanique idéal est le rapport Fcharge/Fentrée. Il vaut dentrée/dcharge.",
            "Une charge de 180 N agit à 10 cm du pivot. L’effort est appliqué perpendiculairement à 60 cm du pivot. Le moment de la charge vaut 180 × 0,10 = 18 N·m. Il suffit de 18 / 0,60 = 30 N. L’avantage est 180 / 30 = 6.",
            "Pour réduire l’effort à charge et bras de charge identiques, quelle modification convient ?",
            ["Éloigner la droite d’action de l’effort du pivot", "Rapprocher cette droite du pivot", "Faire passer cette droite par le pivot"],
            "Un bras plus long permet de produire le même moment avec moins de force. Une droite passant par le pivot donne un moment nul.",
            "Une charge de 240 N agit avec un bras de 15 cm. L’effort opposé possède un bras de 60 cm. Quelle force en N faut-il à l’équilibre, sans unité ?",
            60, "L’effort vaut 240 × 15 / 60 = 60 N. Les deux longueurs emploient la même unité dans ce rapport.",
            "Le levier réduit l’effort au prix d’un déplacement plus grand du point d’application. Il ne crée pas d’énergie.",
        ),
    ]
