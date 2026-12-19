# BAC G2 · Côte d’Ivoire · Mathématiques 2019

Corrigé pédagogique MISSION non officiel. Durée de l’épreuve 3 h, coefficient 4. Les calculs suivent les deux pages du sujet. Deux caractères manquent dans le problème. Leur restitution est expliquée au début de la partie A.

## Exercice 1 · Coût du forage

**1.a. Racines.** Pour P(x) = x² + 9x − 4 140, le discriminant vaut Δ = 9² − 4 × 1 × (−4 140) = 16 641 = 129².

Les solutions sont (−9 − 129)/2 = **−69** et (−9 + 129)/2 = **60**.

**1.b. Inéquation.** On factorise P(x) = (x + 69)(x − 60). Le produit est négatif entre les deux racines et positif à l’extérieur. Il est nul aux deux bornes. L’ensemble des solutions de P(x) ≤ 0 est **[−69 ; 60]**.

**2.a. Coûts des quatrième et cinquième mètres.** On ajoute chaque fois 200 F CFA. Ainsi U₄ = 1 400 + 200 = **1 600 F CFA** et U₅ = 1 600 + 200 = **1 800 F CFA**.

**2.b. Récurrence.** Pour tout entier n ≥ 1, Uₙ₊₁ = Uₙ + 200. La suite est arithmétique de premier terme U₁ = 1 000 et de raison 200.

**2.c. Terme général.** Il y a n − 1 hausses pour atteindre le rang n. Donc Uₙ = 1 000 + 200(n − 1) = **200n + 800**.

**3.a. Coût total.** La somme des n premiers termes est le nombre de termes multiplié par la moyenne des deux extrêmes.

Sₙ = n(U₁ + Uₙ)/2 = n(1 000 + 200n + 800)/2 = **100n² + 900n**.

**3.b. Profondeur maximale.** La contrainte de financement est Sₙ ≤ 414 000. Après division par 100 et passage de tous les termes à gauche, elle devient n² + 9n − 4 140 ≤ 0. D’après 1.b, un nombre entier positif de mètres doit vérifier 1 ≤ n ≤ 60.

Le forage peut donc atteindre **60 m**. À cette profondeur, S₆₀ = 360 000 + 54 000 = 414 000 F CFA. Le mètre suivant coûterait encore U₆₁ = 13 000 F CFA et porterait le total à 427 000 F CFA.

## Exercice 2 · Prix et nombre d’acheteurs

**1.a. Nuage de points.** L’abscisse x compte des centaines de F CFA et l’ordonnée y des milliers d’acheteurs. À l’échelle demandée, reporter x cm vers la droite et y/10 cm vers le haut à partir de l’origine. Placer les huit points sans les relier.

| x | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| y | 125 | 120 | 100 | 80 | 70 | 50 | 40 | 25 |
| Hauteur en cm | 12,5 | 12 | 10 | 8 | 7 | 5 | 4 | 2,5 |

**1.b. Point moyen.** Les sommes sont Σx = 60 et Σy = 610. Donc x̄ = 60/8 = 7,5 et ȳ = 610/8 = 76,25. Placer **G(7,5 ; 76,25)** à 7,5 cm à droite et 7,625 cm au-dessus de l’origine.

**2.a. Variances.** La somme des carrés des abscisses est Σx² = 492. Celle des ordonnées est Σy² = 56 050. On divise par l’effectif 8.

- V(X) = 492/8 − 7,5² = 61,5 − 56,25 = **5,25**.
- V(Y) = 56 050/8 − 76,25² = 7 006,25 − 5 814,0625 = **1 192,1875**.

**2.b. Covariance.** La somme des produits vaut 4 × 125 + 5 × 120 + 6 × 100 + 7 × 80 + 8 × 70 + 9 × 50 + 10 × 40 + 11 × 25 = 3 945.

Cov(X,Y) = 3 945/8 − 7,5 × 76,25 = **−78,75**.

**2.c. Corrélation.** r = Cov(X,Y)/√[V(X)V(Y)] = −78,75/√(5,25 × 1 192,1875) ≈ **−0,9954**. La liaison linéaire est très forte et décroissante. Dans ces observations, le nombre d’acheteurs diminue quand le prix augmente.

**3.a. Droite de régression.** Pour la droite ŷ = ax + b des moindres carrés, a = Cov(X,Y)/V(X) = −78,75/5,25 = −15. Puis b = ȳ − ax̄ = 76,25 + 15 × 7,5 = 188,75. En arrondissant les coefficients à l’unité, on obtient **ŷ = −15x + 189**.

**3.b. Tracé.** Pour x = 5, la droite arrondie donne ŷ = 114. Pour x = 10, elle donne ŷ = 39. Placer (5 ; 114) et (10 ; 39) dans le repère du nuage, puis tracer la droite qui les relie. La droite exacte passe par G. La droite arrondie passe 0,25 millier au-dessus de G, soit 0,25 mm sur le dessin.

**3.c. Estimation.** Au prix de 1 200 F CFA, l’abscisse est 1 200/100 = 12. Avec la droite demandée, ŷ = −15 × 12 + 189 = 9 milliers, soit **9 000 acheteurs**. La droite sans arrondi donne 8 750 acheteurs. Le prix visé dépasse la plage observée, donc cette estimation est une extrapolation.

## Problème · Partie A · Étude de g

Sur la copie du sujet, un signe manque entre x et 1 dans la définition de g. La dérivation de f en B.3.a impose **g(x) = eˣ + x + 1**. Ce choix est confirmé par l’encadrement de la racine. En B.4.a, on lit f(α) = α + 1, car c’est l’ordonnée de l’extremum qui est nécessaire au tableau.

**1.a et 1.b. Limites.** En −∞, eˣ tend vers 0 et x + 1 tend vers −∞, donc g tend vers −∞. En +∞, eˣ et x + 1 tendent tous deux vers +∞, donc g tend vers +∞.

**2.a et 2.b. Dérivée.** g′(x) = eˣ + 1 > 0 sur ℝ. La fonction est strictement croissante.

**3.a. Tableau de variation.**

| x | −∞ | α | +∞ |
|---|---:|---:|---:|
| g′ | + | + | + |
| g | −∞ ↗ | 0 | ↗ +∞ |

**3.b. Racine.** La continuité de g et ses limites opposées assurent l’existence d’un zéro par le théorème des valeurs intermédiaires. La stricte croissance en garantit l’unicité.

**3.c. Encadrement.** g(−1,28) ≈ −0,001963 et g(−1,27) ≈ 0,010832. Ainsi **−1,28 < α < −1,27**, avec α ≈ −1,278465.

**4. Signe.** Pour x < α, la croissance donne g(x) < g(α) = 0. Pour x > α, elle donne g(x) > 0.

## Problème · Partie B · Courbe, asymptotes et tangente

On étudie f(x) = x eˣ/(eˣ + 1). Le dénominateur est strictement positif sur ℝ.

**1. Limite à gauche.** En posant t = −x, on a x eˣ = −t/eᵗ, qui tend vers 0 lorsque t tend vers +∞. Le dénominateur tend vers 1. Ainsi f(x) tend vers 0 en −∞. L’axe des abscisses est asymptote horizontale à gauche. La courbe l’approche par-dessous puisque f(x) < 0 pour x < 0.

**2.a. Limite à droite.** On divise par eˣ et on obtient f(x) = x/(1 + e⁻ˣ). Le dénominateur tend vers 1 et le numérateur vers +∞, donc f tend vers +∞.

**2.b et 2.c. Asymptote oblique.** La différence f(x) − x vaut −x/(eˣ + 1). Elle tend vers 0 en +∞ par croissance comparée. La droite D d’équation **y = x** est donc asymptote à droite. La différence a le signe de −x. La courbe se situe au-dessus de D pour x < 0, rencontre D en O(0 ; 0) et se situe en dessous pour x > 0.

**3.a. Dérivée.** Le numérateur u = x eˣ a pour dérivée u′ = (1 + x)eˣ. Le dénominateur v = eˣ + 1 a pour dérivée v′ = eˣ. La formule du quotient donne

f′(x) = [(1 + x)eˣ(eˣ + 1) − x e²ˣ] / (eˣ + 1)².

En factorisant eˣ, il reste (1 + x)(eˣ + 1) − x eˣ = eˣ + x + 1. Ainsi **f′(x) = eˣg(x)/(eˣ + 1)²**.

**3.b et 3.c. Signe et variations.** Le facteur eˣ/(eˣ + 1)² est positif. La dérivée a donc le signe de g. La fonction décroît strictement jusqu’à α puis croît strictement à partir de α.

**4.a. Valeur minimale.** La relation g(α) = 0 entraîne eᵅ = −α − 1 et eᵅ + 1 = −α. Puisque α ≠ 0, f(α) = α(−α − 1)/(−α) = **α + 1 ≈ −0,278465**.

**4.b. Tableau de variation.**

| x | −∞ | α | +∞ |
|---|---:|---:|---:|
| f′ | − | 0 | + |
| f | 0 ↘ | α + 1 | ↗ +∞ |

**5.a. Tangente.** f(0) = 0 et f′(0) = 1 × (1 + 0 + 1)/(1 + 1)² = 1/2. La droite T a donc pour équation **y = x/2**.

**5.b. Construction.** Prendre 2 cm par unité sur les deux axes. Par l’origine et (2 ; 2), tracer D. Par l’origine et (2 ; 1), tracer T. Placer le minimum voisin de (−1,278 ; −0,278) avec sa tangente horizontale et les points suivants arrondis au centième.

| x | −4 | −3 | −2 | −1 | 0 | 1 | 2 | 3 | 4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| f(x) | −0,07 | −0,14 | −0,24 | −0,27 | 0 | 0,73 | 1,76 | 2,86 | 3,93 |

À gauche, partir près de l’axe horizontal, descendre jusqu’au minimum puis remonter vers O. Traverser O en suivant la tangente T et se rapprocher de D par-dessous à droite. Pour contrôler la symétrie des valeurs du tableau, vérifier que f(x) − f(−x) = x.
