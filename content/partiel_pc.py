"""Partiel de troisième et entraînements distincts d’après deux barèmes concordants.

Le moteur attend des points entiers. Une unité représente donc 0,5 point.
Les huit clés isolées du second sujet (1A et 1B) n'ont pas d'énoncés vérifiables.
"""

from server import validate


def _block(key, kind, text, points=0, **data):
    return dict(id=key, type=kind, schema=1, alt="", data=dict(text=text, **data),
                settings={"points": points} if points else {})


def _q(key, question, options, index, why, points=1):
    return _block(key, "choice", question, points, options=options, answer=index, feedback=why)


def _n(key, question, answer, why, points=1):
    return _block(key, "gap", question + " Écris un entier sans unité.", points,
                  answer=str(answer), feedback=why)


def _activity(number, title, skill, setup, method, items, card, reverse, summary, supplement=False):
    points = sum(item["settings"]["points"] for item in items)
    if supplement:
        prefix = "Complément"
        source = "Révision de troisième · Questions reformulées à partir d’un autre barème. Énoncé complet indisponible."
        mark = f"Cet entraînement distinct vaut {points} unités de 0,5 point."
    else:
        prefix = "Partiel de décembre"
        source = "Physique-Chimie · Troisième · Décembre 2026 · Adaptation du sujet et de sa correction."
        mark = (f"Exercice {number} sur 3 · {points // 2} points sur 20. Chaque unité du lecteur vaut "
                "0,5 point. Prévois 2 h pour les trois exercices avec une calculatrice scientifique.")
    label = f"{prefix} {number} · {title}"
    doc = dict(schema=1, subject="Physique-Chimie", level="BEPC", title=label,
               skill=skill, source=source, blocks=[
                   _block("situation", "situation", mark + "\n" + setup),
                   _block("objective", "objective", skill),
                   _block("method", "text", method),
                   *items,
                   _block("card", "card", card, answer=reverse),
                   _block("summary", "summary", summary),
               ])
    validate(doc)
    return dict(content=doc, series=[], ref=dict(status="revision", scope="3e",
                                                  topic=label, urls=[]))


def _forces():
    body = "Un morceau de bois flotte au repos sous deux forces. "
    symbols = ["Pₐ (poussée d’Archimède)", "a (masse volumique)", "P (poids réel)"]
    expressions = [
        ("aₗ × Vᵢ × g", 0, "Le liquide déplacé a une masse aₗVᵢ. Son poids donne la poussée."),
        ("m × g", 2, "Le poids vaut la masse du corps multipliée par l’intensité de la pesanteur."),
        ("m / V", 1, "La masse volumique est le quotient de la masse par le volume du même corps."),
        ("Pₐ + P′", 2, "À l’équilibre, la poussée et la tension du fil compensent ensemble le poids réel."),
        ("P − P′", 0, "La diminution du poids mesuré lors de l’immersion correspond à la poussée."),
    ]
    data = "En B, un objet de 2 kg tombe à 6 m/s, à 4 m du sol de référence. On prend g = 10 N/kg. "
    return _activity(1, "Flottaison, forces et énergies",
        "Décrire un équilibre, relier cinq expressions à leurs grandeurs et calculer trois énergies.",
        "Un morceau de bois flotte. Plus loin, un objet passe en chute au point B. "
        "Complète les six blancs, puis retrouve les cinq liens entre grandeurs et formules.",
        "Le septième blanc est donné. La poussée s’applique au centre de poussée. "
        "Dans les formules, P et P′ désignent le poids réel et le poids apparent. "
        "Vᵢ est le volume immergé et aₗ la masse volumique du liquide. Distingue direction, sens et valeur.",
        [
            _q("a1", body + "Il est soumis à son …", ["volume", "poids", "centre de poussée"], 1,
               "La Terre attire le bois. Cette force se nomme le poids."),
            _q("a2", body + "Avec le poids agit aussi …",
               ["la masse", "la gravité du bois", "la poussée d’Archimède"], 2,
               "Le liquide exerce sur le bois une force résultante dirigée vers le haut."),
            _q("a3", body + "Le poids et la poussée sont de …",
               ["même direction", "directions perpendiculaires", "directions obliques distinctes"], 0,
               "Les deux droites d’action sont confondues et verticales."),
            _q("a4", body + "Les deux forces ont des sens …", ["identiques", "contraires"], 1,
               "Le poids est dirigé vers le bas et la poussée vers le haut."),
            _q("a5", body + "Les deux forces sont de même …", ["point d’application", "sens", "valeur"], 2,
               "Leur somme vectorielle est nulle. Le poids et la poussée ont donc la même intensité."),
            _q("a6", body + "Le poids s’applique au centre de …", ["gravité", "poussée", "la surface mouillée"], 0,
               "Le centre de gravité concerne le poids. Le centre de poussée est celui du volume déplacé en liquide homogène."),
            *[_q(f"b{i}", f"Pour un solide suspendu au repos dans un liquide, P′ est le poids apparent. "
                   f"À quelle grandeur correspond {expr} ?", list(symbols), index, why)
              for i, (expr, index, why) in enumerate(expressions, 1)],
            _q("c1", data + "Quelle est son énergie cinétique ?",
               ["36 J", "18 J", "72 J"], 0, "Ec = ½mv² = ½ × 2 × 6² = 36 J."),
            _q("c2", data + "Quelle est son énergie potentielle de pesanteur ?",
               ["40 J", "80 J", "160 J"], 1, "Ep = mgh = 2 × 10 × 4 = 80 J."),
            _q("c3", data + "Quelle est son énergie mécanique ?",
               ["58 J", "232 J", "116 J"], 2, "Em = ½mv² + mgh = 36 + 80 = 116 J."),
            _q("d1", "Comment définir une force ?",
               ["Une action mécanique sur un corps", "La quantité de matière d’un corps", "La distance entre deux corps"], 0,
               "Une action mécanique peut mettre un corps en mouvement, modifier ce mouvement, déformer le corps ou contribuer à son équilibre."),
            _q("d2", "Qu’est-ce que l’énergie cinétique d’un corps ?",
               ["Son énergie liée à sa hauteur", "Son énergie liée à sa vitesse", "La durée de son mouvement"], 1,
               "L’énergie cinétique dépend de la masse et de la vitesse dans le référentiel choisi."),
        ],
        "À quelles conditions deux forces maintiennent-elles un solide au repos ?",
        "Même droite d’action, sens contraires et même valeur.",
        "Le poids s’exprime en newtons. Les énergies s’expriment en joules. Au point B, on additionne les deux formes d’énergie.")


def _immersion():
    data = "Un dynamomètre indique 3 N dans l’air et 2 N dans l’eau pour un même solide totalement immergé. "
    return _activity(2, "Mesurer un volume par immersion",
        "Calculer une poussée, une masse et un volume, puis représenter une force à l’échelle.",
        data + "Le solide suspendu ne touche ni la paroi ni le fond. La masse volumique de l’eau vaut 1 kg/dm³ et g = 10 N/kg.",
        "Figure 1 • Le solide pend dans l’air. Figure 2 • Le solide est sous l’eau, toujours suspendu. "
        "Figure 3 • Dessine sur papier le bac rempli d’eau et le solide rectangulaire entièrement sous la surface. "
        "Pour les calculs, néglige la poussée de l’air.",
        [
            _q("q11", "Figure 1. Que mesure le dynamomètre indiquant 3 N dans l’air ?",
               ["La masse", "Le poids apparent dans l’eau", "Le poids réel du solide"], 2,
               "À l’arrêt dans l’air, la tension du ressort équilibre le poids de 3 N."),
            _q("q12", "Figure 2. Que représentent les 2 N lus au dynamomètre sous immersion ?",
               ["Le poids apparent", "La poussée de l’eau", "Le poids réel"], 0,
               "Le ressort porte une partie du poids. L’eau exerce aussi une force vers le haut."),
            _q("q2f", "Un solide est suspendu au repos dans l’eau. Comment exprimer la poussée avec le poids réel P et le poids apparent P′ ?",
               ["P′ − P", "P − P′", "P + P′"], 1, "À l’équilibre P = P′ + Pₐ, donc Pₐ = P − P′.", 2),
            _n("q2n", data + "Combien vaut la poussée en N ?", 1, "Pₐ = 3 N − 2 N = 1 N."),
            _q("q31f", "Quelle expression donne la masse du solide à partir du poids réel P et de g ?",
               ["P × g", "g / P", "P / g"], 2, "P = mg. Divise les deux membres par g pour trouver m.", 2),
            _q("q31n", "Un solide pèse 3 N dans l’air avec g = 10 N/kg. Quelle est sa masse ?",
               ["0,3 kg", "0,2 kg", "30 kg"], 0, "m = 3 / 10 = 0,3 kg, soit 300 g. La masse ne change pas lors de l’immersion."),
            _q("q32f", "Un solide totalement immergé subit une poussée Pₐ. L’eau a pour masse volumique aₑ. Quel est le volume du solide ?",
               ["Pₐ × aₑ × g", "Pₐ / (aₑ × g)", "aₑ × g / Pₐ"], 1,
               "Le volume déplacé est celui du solide entier, donc Pₐ = aₑVg et V = Pₐ / (aₑg).", 2),
            _n("q32n", data + "Avec aₑ = 1 kg/dm³ et g = 10 N/kg, quel est son volume en cm³ ?", 100,
               "V = (3 − 2) / (1 × 10) = 0,1 dm³. Comme 1 dm³ = 1 000 cm³, le volume vaut 100 cm³."),
            _n("q4l", data + "À l’échelle de 1 cm pour 0,5 N, quelle longueur en cm donner à la flèche de poussée ?", 2,
               "La poussée vaut 1 N. La longueur à tracer est 1 / 0,5 = 2 cm."),
            _q("q4v", "Figure 3. Sur papier, trace la poussée de l’eau sur un pavé totalement immergé. Quel tracé convient ?",
               ["Depuis le centre, verticalement vers le bas", "Depuis le bord droit, horizontalement vers la gauche",
                "Depuis le centre, verticalement vers le haut"], 2,
               "Trace les diagonales du rectangle. De leur intersection, centre du volume déplacé, fais partir une flèche verticale ascendante de 2 cm notée Pₐ.", 2),
        ],
        "Pourquoi l’immersion complète permet-elle de mesurer tout le volume du solide ?",
        "Le volume d’eau déplacée est alors égal au volume total du solide.",
        "La lecture diminue de 1 N. Le solide de 300 g déplace 100 cm³ d’eau. Vérifie toi-même sur papier l’origine, le sens et la longueur de la flèche.")


def _stairs():
    data = "Un élève de 65 kg monte de 7 m en 30 s avec g = 10 N/kg. "
    return _activity(3, "Travail du poids dans un escalier",
        "Distinguer la valeur absolue d’un travail résistant de sa valeur signée et calculer la puissance moyenne.",
        data + "Il rejoint sa salle d’examen à l’étage.",
        "Utilise la hauteur gagnée, pas la longueur de l’escalier. Donne les grandeurs positives demandées en valeur absolue. "
        "Pour le travail signé, tiens compte du sens de la force par rapport au mouvement.",
        [
            _q("q11", "Comment définir le travail d’une force constante pour un déplacement de longueur L dans sa direction et dans son sens ?",
               ["Le produit F × L", "Le quotient F / L", "La somme F + L"], 0,
               "Le travail mesure le transfert d’énergie par une force lors du déplacement de son point d’application. Dans ce cas W = FL, en joules.", 2),
            _q("q12", "Quelle expression définit la puissance mécanique moyenne pour un travail W effectué en une durée Δt ?",
               ["W × Δt", "Δt / W", "W / Δt"], 2,
               "On rapporte le travail à la durée. Un watt correspond à un joule par seconde.", 2),
            _q("q2f", "Un élève de masse m monte d’une hauteur h. Quelle formule donne la valeur absolue du travail de son poids ?",
               ["mg / h", "mgh", "mh / g"], 1, "Le poids vaut mg et la variation d’altitude vaut h. La grandeur recherchée est leur produit."),
            _n("q2n", data + "Quelle est la valeur absolue du travail du poids en J ?", 4550,
               "65 × 10 × 7 = 4 550 J. En convention signée, le travail du poids pendant la montée vaut −4 550 J."),
            _q("q3a", "Quel type de travail le poids effectue-t-il quand l’élève monte à l’étage ?",
               ["Moteur", "Nul", "Résistant"], 2, "Le travail du poids est négatif pendant une montée. Il est donc résistant."),
            _q("q3b", "Pourquoi le poids effectue-t-il un travail résistant lors d’une montée ?",
               ["Il est dirigé vers le bas tandis que l’altitude augmente", "Il est horizontal", "La masse augmente avec l’altitude"], 0,
               "Le poids s’oppose à la composante verticale du déplacement, même si les marches comportent aussi un déplacement horizontal."),
            _q("q4f", "Pour une montée de hauteur h en durée Δt, quelle est la valeur absolue de la puissance moyenne du poids ?",
               ["mgh × Δt", "mgh / Δt", "mg / (h × Δt)"], 1,
               "La grandeur du travail mgh doit être divisée par la durée en secondes."),
            _q("q4n", data + "Quelle est la valeur absolue de la puissance moyenne du poids, arrondie au centième ?",
               ["151,66 W", "4 550 W", "151,67 W"], 2,
               "4 550 / 30 = 151,666… W, soit 151,67 W au centième. 151,66 W est une troncature. La puissance moyenne signée du poids vaut −151,67 W."),
        ],
        "Le poids fournit-il un travail moteur pendant la montée ?",
        "Non. Il s’oppose au gain d’altitude et son travail est résistant.",
        "La montée demande un gain d’énergie potentielle de 4 550 J. Le poids effectue un travail de −4 550 J et sa puissance moyenne est de −151,67 W.")


def _basics():
    return _activity(1, "Poids et électrolyse",
        "Relier le poids à la masse puis identifier les électrodes et les produits de l’électrolyse.",
        "Dans cette révision, complète uniquement les notions documentées de l’autre évaluation.",
        "Imagine une représentation de l’électrolyse de l’eau avec deux électrodes inertes et un générateur de courant continu. "
        "On étudie les gaz produits, sans réaliser de manipulation.",
        [
            _q("pc1", "Que représente le poids d’un objet près du sol terrestre ?",
               ["La force exercée par la Terre sur cet objet", "Son volume", "Sa vitesse de chute"], 0,
               "Cette force d’attraction est dirigée vers le centre de la Terre."),
            _q("pc2", "En un même lieu, quelle relation lie la valeur du poids à la masse ?",
               ["Le poids est indépendant de la masse", "Le poids est proportionnel à la masse", "Le poids diminue quand la masse augmente"], 1,
               "P = mg. À g constant, doubler la masse double le poids."),
            _q("ch1", "En électrolyse, comment se nomme l’électrode reliée au pôle négatif du générateur ?",
               ["L’anode", "L’isolant", "La cathode"], 2, "Le dihydrogène se forme à la cathode dans l’électrolyse de l’eau."),
            _q("ch2", "En électrolyse, quelle électrode est reliée au pôle positif du générateur ?",
               ["L’anode", "La cathode", "Le voltmètre"], 0, "Lors de la décomposition de l’eau, le dioxygène se dégage à l’anode."),
            _q("ch3", "Les niveaux de liquide dans les tubes renversés où les gaz s’accumulent…",
               ["augmentent", "diminuent", "ne changent pas"], 1,
               "Le gaz recueilli prend de la place dans chaque tube et repousse une partie du liquide."),
            _q("ch4", "Quelle substance se décompose pour former H₂ et O₂ lors de l’électrolyse de l’eau ?",
               ["Le diazote", "Le dioxyde de carbone", "L’eau"], 2,
               "Les molécules d’eau fournissent les atomes d’hydrogène et d’oxygène des produits."),
            _q("ch5", "À température ambiante, sous quelle forme se dégagent le dihydrogène et le dioxygène ?",
               ["Des gaz", "Des solides", "Des liquides"], 0, "Les bulles correspondent à des produits gazeux."),
            _q("ch6", "Quelle transformation produit du dihydrogène et du dioxygène à partir de l’eau ?",
               ["Une simple évaporation", "Une réaction chimique", "Une fusion"], 1,
               "On obtient de nouvelles espèces chimiques. Un changement d’état conserverait des molécules H₂O."),
        ],
        "À quelle électrode de l’électrolyse de l’eau apparaît le dihydrogène ?",
        "À la cathode, reliée au pôle négatif du générateur.",
        "À g donné, le poids est proportionnel à la masse. L’électrolyse transforme l’eau en deux gaz différents.",
        supplement=True)


def _descent():
    data = "Un solide de 200 g part du repos en A, à 20 cm au-dessus du point C, et descend sans frottement. On prend g = 10 N/kg. "
    return _activity(2, "Une descente sans frottement",
        "Identifier les formes d’énergie en trois positions et calculer la vitesse d’arrivée.",
        data + "Le point B est situé entre A et C, à une hauteur intermédiaire. L’énergie potentielle est nulle en C.",
        "Avant de calculer une énergie en joules, exprime la masse en kilogrammes, la hauteur en mètres et la vitesse en mètres par seconde.",
        [
            _q("q11", "Quelle forme d’énergie est associée au mouvement d’un corps ?",
               ["L’énergie potentielle", "L’énergie cinétique", "L’énergie chimique"], 1,
               "Pour une vitesse v, l’énergie cinétique d’un corps de masse m vaut ½mv².", 2),
            _q("q12", "À quoi est liée l’énergie potentielle de pesanteur d’un solide près de la Terre ?",
               ["À sa position verticale par rapport à un niveau choisi", "Uniquement à sa vitesse", "À la couleur de sa surface"], 0,
               "À masse et pesanteur constantes, cette énergie augmente avec l’altitude relative.", 2),
            _q("q21", "Un solide est immobile en A, au-dessus du niveau de référence. Quelle énergie mécanique est non nulle au départ ?",
               ["Cinétique seule", "Cinétique et potentielle", "Potentielle seule"], 2, "Au départ v = 0, donc Ec = 0 et Ep est positive."),
            _q("q22", "Au point C de hauteur nulle, le solide avance. Sous quelle forme se trouve son énergie mécanique ?",
               ["Cinétique seule", "Potentielle seule", "Les deux à parts égales"], 0, "À la référence Ep = 0 et le mouvement donne Ec positive."),
            _q("q23", "Au point intermédiaire B, le solide avance encore au-dessus du niveau de référence. Quelles énergies sont positives ?",
               ["Cinétique seule", "Cinétique et potentielle", "Potentielle seule"], 1,
               "Sa vitesse et sa hauteur sont toutes deux non nulles. Les deux énergies contribuent à Em."),
            _q("q31f", "Au repos en A, à la hauteur h au-dessus du niveau choisi, que vaut l’énergie mécanique initiale ?",
               ["½mv² uniquement", "mgh + mg", "mgh"], 2, "Ec est nulle, donc Em(A) = Ep(A) = mgh."),
            _q("q31n", data + "Quelle énergie mécanique possède-t-il en A si Ep(C) = 0 ?",
               ["0,4 J", "4 J", "400 J"], 0, "200 g = 0,2 kg et 20 cm = 0,2 m. Em(A) = 0,2 × 10 × 0,2 = 0,4 J."),
            _q("q32", "Lors d’une descente sous l’effet du poids, sans frottement ni apport extérieur, Em(A) vaut 0,4 J. Que vaut Em(C) ?",
               ["0 J", "0,4 J", "0,8 J"], 1, "La somme des énergies cinétique et potentielle se conserve."),
            _q("q33f", "À l’arrivée en C, toute l’énergie mécanique E est cinétique. Comment calculer la vitesse ?",
               ["E / m", "√(m / 2E)", "√(2E / m)"], 2, "E = ½mv² entraîne v² = 2E / m. La vitesse est la racine positive.", 2),
            _n("q33n", data + "Quelle vitesse en m/s atteint-il en C ?", 2, "v = √(2 × 0,4 / 0,2) = √4 = 2 m/s."),
            _q("q4", "Quelle conversion d’énergie explique l’accélération en descente sans frottement ?",
               ["Potentielle vers cinétique", "Cinétique vers potentielle", "Cinétique vers thermique"], 0,
               "La diminution de l’énergie potentielle compense exactement l’augmentation de l’énergie cinétique."),
        ],
        "Que devient l’énergie mécanique pendant une descente sans perte ni apport extérieur ?",
        "Elle reste constante alors que l’énergie potentielle se transforme en énergie cinétique.",
        "La descente de 20 cm convertit 0,4 J d’énergie potentielle en 0,4 J d’énergie cinétique. La vitesse finale atteint 2 m/s.",
        supplement=True)


def _gases():
    volume = "L’électrolyse de l’eau produit 60 cm³ de gaz mesurés à même température et pression. "
    return _activity(3, "Deux gaz issus de l’eau",
        "Identifier les gaz, équilibrer les réactions inverses et déduire deux volumes d’un volume total.",
        volume + "Le volume de gaz A est le double de celui de B.",
        "Raisonne sur les observations rapportées. L’identification des gaz relève d’une démonstration encadrée. "
        "Pour vérifier une équation, compte séparément les atomes H et O de chaque côté.",
        [
            _q("q11", "L’électrolyse de l’eau donne deux fois plus de gaz A que de gaz B en volume. Quel est A ?",
               ["Le dioxygène O₂", "Le dihydrogène H₂", "Le diazote N₂"], 1,
               "Deux volumes de dihydrogène accompagnent un volume de dioxygène."),
            _q("q12", "Pendant l’électrolyse de l’eau, le volume du gaz B est le plus faible. Quel est ce gaz ?",
               ["Le dioxygène O₂", "Le dihydrogène H₂", "La vapeur d’eau"], 0,
               "Le dioxygène représente un tiers du volume total des deux produits gazeux."),
            _q("q2", "Dans une démonstration, quelle observation identifie le dioxygène ?",
               ["L’eau de chaux se trouble", "La bûchette incandescente s’éteint", "La bûchette incandescente se ravive"], 2,
               "Le dioxygène favorise la combustion et ravive l’incandescence.", 2),
            _q("q31", "Quelle équation équilibrée représente l’électrolyse de l’eau ?",
               ["2 H₂O → 2 H₂ + O₂", "H₂O → H₂ + O₂", "2 H₂ + O₂ → 2 H₂O"], 0,
               "Les quatre atomes d’hydrogène et les deux atomes d’oxygène sont conservés."),
            _q("q32", "Quelle équation représente la synthèse de l’eau ?",
               ["2 H₂O → 2 H₂ + O₂", "2 H₂ + O₂ → 2 H₂O", "H₂ + O₂ → H₂O"], 1,
               "La synthèse a pour produit l’eau. Deux molécules H₂ et une molécule O₂ donnent deux molécules H₂O."),
            _q("q41f", "Deux volumes de H₂ pour un volume de O₂ sont recueillis. Comment trouver le volume de O₂ dans le total V ?",
               ["V / 2", "2V / 3", "V / 3"], 2, "Le total contient trois parts dont une seule de dioxygène."),
            _n("q41n", volume + "Quel est le volume de dioxygène en cm³ ?", 20, "Une part sur trois donne 60 / 3 = 20 cm³."),
            _q("q42f", "À température et pression égales, quel rapport relie les volumes des deux gaz issus de l’eau ?",
               ["V(H₂) = 2 V(O₂)", "V(H₂) = V(O₂)", "V(H₂) = V(O₂) / 2"], 0,
               "Les coefficients des produits donnent le rapport 2 pour 1."),
            _n("q42n", volume + "Quel est le volume de dihydrogène en cm³ ?", 40, "Deux parts sur trois donnent 2 × 20 = 40 cm³. Vérification, 40 + 20 = 60."),
        ],
        "Dans le mélange de gaz issu de l’électrolyse de l’eau, quelle fraction du volume correspond à H₂ ?",
        "Deux tiers du volume total, à mêmes température et pression.",
        "Le gaz A est H₂, de volume 40 cm³. Le gaz B est O₂, de volume 20 cm³. La synthèse inverse le bilan de l’électrolyse.",
        supplement=True)


def collection():
    return [_forces(), _immersion(), _stairs(), _basics(), _descent(), _gases()]
