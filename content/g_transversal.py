"""Mathématiques communes. Le filtre GC2 est éditorial, sans équivalence présumée."""

from tech_lessons import lesson

STATLECT = "https://www.statlect.com/"
PROBABILITY = STATLECT + "fundamentals-of-probability/"


def collection():
    return [
        lesson(
            "GC2",
            "Mathématiques",
            "Former des groupes sans compter deux fois la même équipe",
            "Distinguer une combinaison d’une affectation à des postes différents.",
            STATLECT + "mathematical-tools/combinations",
            "Six élèves d’un club doivent former une délégation de deux personnes. Le responsable annonce 30 délégations possibles. Awa remarque qu’il a compté deux fois sa délégation avec Yao. Comment vérifier ?",
            "Écris d’abord ce qui définit un résultat. Si les deux personnes ont le même rôle, Awa avec Yao et Yao avec Awa désignent la même délégation. Pour n personnes distinctes et deux choix successifs sans répétition, il y a n possibilités au premier rang puis n − 1 au second. Le produit n(n − 1) compte des listes ordonnées. Pour compter des paires, divise par les deux ordres possibles. Pour trois personnes de même rôle, chaque groupe est décrit par 3 × 2 × 1 = 6 listes. On divise donc n(n − 1)(n − 2) par 6. Ces divisions supposent que tous les groupes de la taille demandée sont autorisés.",
            "Pour le club, 6 × 5 = 30 listes correspondent à 30 ÷ 2 = 15 délégations. On peut contrôler en numérotant les élèves. Le premier a cinq partenaires de numéro supérieur, le deuxième en a quatre, puis viennent trois, deux et un. La somme vaut 15. Si les deux postes sont porte-parole et secrétaire, permuter les élèves change leur mission et les 30 listes sont alors distinctes.",
            "Parmi 8 élèves, combien de binômes de même rôle peut-on former, sans répétition ?",
            ["28", "56", "16"],
            "Les 8 × 7 = 56 choix ordonnés contiennent exactement deux descriptions de chaque paire. On obtient 28 binômes. Multiplier 8 par le nombre de places ne décrit pas les choix successifs.",
            "Un jury de trois personnes de même rôle est choisi parmi 7 volontaires distincts. Combien de jurys différents peut-on former ?",
            "35",
            "On compte 7 × 6 × 5 = 210 listes sans répétition. Les six ordres de chaque trio décrivent le même jury. Le quotient 210 ÷ 6 vaut 35.",
            "Avant tout calcul, échange mentalement deux noms. Si le résultat reste identique, il faut éliminer les répétitions dues à l’ordre.",
        ),
        lesson(
            "GC2",
            "Mathématiques",
            "Choisir le bon dénominateur dans un tableau à double entrée",
            "Calculer une probabilité conditionnelle et la distinguer de la probabilité de l’événement inversement conditionné.",
            PROBABILITY + "conditional-probability",
            "Sur 80 inscriptions à deux ateliers, 30 concernent le dessin et 50 le calcul. Parmi elles, 18 inscriptions au dessin et 12 au calcul ont été faites le matin. On tire uniformément une fiche parmi les 80. On apprend qu’elle concerne le dessin.",
            "Une information certaine réduit l’ensemble des cas possibles. Pour calculer la probabilité de A sachant B, garde seulement les cas réalisant B, puis compte ceux qui réalisent aussi A. Pour des fiches équiprobables, P(A sachant B) = effectif de A et B ÷ effectif de B. Il faut au moins un cas dans B. Pour éviter les confusions, inscris les deux catégories en lignes, les moments en colonnes et recalcule les totaux. La question « parmi les fiches de dessin » impose le total de cette ligne, même si le tableau comporte d’autres lignes.",
            "La ligne dessin contient 18 fiches du matin et 12 de l’après-midi. La ligne calcul contient 12 et 38 fiches. Sachant que la fiche concerne le dessin, la probabilité d’une inscription le matin vaut 18/30 = 60 %. Pour une fiche du matin, la probabilité de calcul vaut 12/30 = 40 %. En sens inverse, parmi les fiches de calcul, la part du matin vaut 12/50 = 24 %. Les 12 fiches communes restent les mêmes, mais la population de référence change.",
            "Sur 30 inscriptions au dessin et 50 au calcul, 18 en dessin et 12 en calcul ont lieu le matin. Toutes les autres ont lieu l’après-midi. Parmi celles de l’après-midi, quelle proportion concerne le dessin ?",
            ["24 %", "40 %", "15 %"],
            "Les 12 inscriptions au dessin de l’après-midi font partie des 12 + 38 = 50 inscriptions de cette période. Le quotient 12/50 vaut 24 %. Les 40 % utilisent l’ensemble des inscriptions au dessin et les 15 % utilisent les 80 fiches.",
            "Sur 120 dossiers, 45 ont été déposés en ligne. Parmi ces 45 dossiers, 36 sont complets. Donne le pourcentage de dossiers complets parmi les dépôts en ligne, sans le symbole %.",
            "80",
            "Le groupe imposé comporte 45 dossiers. Le calcul 100 × 36 ÷ 45 donne 80. Le quotient 36/120 décrirait la part de l’ensemble des dossiers qui sont à la fois complets et déposés en ligne.",
            "Souligne le groupe qui suit « parmi » ou « sachant que ». Son effectif est le dénominateur du calcul.",
        ),
        lesson(
            "GC2",
            "Mathématiques",
            "Vérifier si deux événements sont indépendants",
            "Comparer la fréquence d’une intersection au produit des fréquences sur un ensemble fini.",
            PROBABILITY + "independent-events",
            "Dans un lot de 100 fiches, 40 portent une pastille bleue et 25 un triangle. Dix fiches portent les deux signes. Lors d’un tirage uniforme, connaître la couleur change-t-il la probabilité d’obtenir un triangle ?",
            "Deux événements A et B sont indépendants lorsque P(A et B) = P(A) × P(B). Dans un ensemble fini où chaque élément a la même chance d’être choisi, on peut utiliser directement les effectifs. Si N est l’effectif total, l’indépendance impose N × effectif commun = effectif de A × effectif de B. Cette écriture évite les erreurs d’arrondi. Deux événements incompatibles ne se produisent jamais ensemble. Lorsque tous deux ont une probabilité positive, leur intersection nulle empêche donc l’indépendance.",
            "Ici, P(bleu) = 40/100 et P(triangle) = 25/100. Le produit vaut 0,10, exactement la proportion des 10 fiches communes. On retrouve la même conclusion en comptant 10 triangles sur 40 fiches bleues, soit 25 %, comme dans l’ensemble du lot. Cette égalité décrit ce tirage dans ce lot précis. Elle ne permet pas de conclure pour une autre fabrication.",
            "Une carte tirée uniformément parmi 20 cartes porte une seule couleur. Il y a 8 cartes vertes et 12 cartes rouges. Comment se comportent les événements « verte » et « rouge » ?",
            ["Incompatibles et dépendants", "Incompatibles et indépendants", "Compatibles et indépendants"],
            "Aucune carte n’est à la fois verte et rouge. La probabilité commune vaut zéro, tandis que le produit (8/20) × (12/20) = 0,24 est positif. L’indépendance est donc impossible.",
            "On tire uniformément une fiche parmi 60. Il y a 24 fiches marquées A et 15 marquées B. Quel effectif doit porter les deux marques pour que les événements soient indépendants ?",
            "6",
            "Si x est l’effectif commun, 60x = 24 × 15 = 360. On obtient x = 6. Parmi les fiches A, la part de B vaut alors 6/24, soit le même quart que 15/60.",
            "L’incompatibilité concerne l’absence de cas communs. L’indépendance se vérifie en comparant la probabilité commune au produit des probabilités.",
        ),
        lesson(
            "GC2",
            "Mathématiques",
            "Prévoir un coût moyen à partir de plusieurs scénarios",
            "Calculer et interpréter l’espérance d’une variable aléatoire discrète exprimée en F CFA.",
            PROBABILITY + "expected-value",
            "Une association estime le coût de livraison d’un colis selon la zone desservie. Elle paie 500 F CFA dans la première zone, 800 dans la deuxième et 1 500 dans la troisième. Toutes les destinations ne sont pas aussi fréquentes.",
            "Appelle X le coût d’un envoi choisi au hasard. Commence par énumérer des scénarios qui couvrent tous les cas et qui ne se chevauchent pas. Attribue à chacun une probabilité entre 0 et 1 et vérifie que leur somme vaut 1. Multiplie ensuite chaque coût par sa probabilité et additionne ces contributions. L’espérance obtenue s’exprime dans l’unité du coût. C’est une moyenne théorique qui sert à préparer un budget sur de nombreux envois comparables. Elle ne garantit ni le montant d’une facture individuelle ni le respect d’un budget donné.",
            "Supposons les probabilités des trois zones égales à 0,50, 0,30 et 0,20. Leur somme vaut 1. Les contributions sont 500 × 0,50 = 250, 800 × 0,30 = 240 et 1 500 × 0,20 = 300. L’espérance vaut 790 F CFA. Pour 40 envois de même répartition théorique, le coût total attendu est 40 × 790 = 31 600 F CFA. Aucune facture ne sera pourtant de 790 F CFA dans ce modèle.",
            "Un envoi coûte 400 F CFA avec une probabilité de 0,75 et 1 200 F CFA sinon. Quel est son coût moyen théorique ?",
            ["600 F CFA", "800 F CFA", "400 F CFA"],
            "La seconde probabilité vaut 1 − 0,75 = 0,25. Le calcul 400 × 0,75 + 1 200 × 0,25 donne 300 + 300 = 600 F CFA. La moyenne simple de 800 F CFA supposerait deux cas équiprobables.",
            "Une intervention génère un supplément de 0 F CFA dans 70 % des cas, 500 F CFA dans 20 % des cas et 2 000 F CFA dans les autres cas. Donne le supplément moyen théorique en F CFA.",
            "300",
            "Le troisième scénario représente 100 − 70 − 20 = 10 % des cas. La somme pondérée vaut 0 × 0,70 + 500 × 0,20 + 2 000 × 0,10 = 300 F CFA. Il faut compter les cas sans supplément dans la répartition.",
            "Vérifie que la somme des probabilités vaut 1 et que l’espérance reste comprise entre le plus petit et le plus grand coût.",
        ),
    ]
