# BAC G2 · Côte d’Ivoire · Mathématiques 2026

Corrigé pédagogique MISSION non officiel. Durée de l’épreuve 3 h, coefficient 4. Les calculs ci-dessous se fondent sur les deux pages du sujet.

## Exercice 1 · QCM · 3 points

Réponses à reporter sur la copie : 1 B, 2 C, 3 A, 4 B, 5 C, 6 A.

1. B. Pour a > 0 et b > 0, ln(a) − ln(b) = ln(a/b). La différence des logarithmes correspond au quotient de leurs arguments.

2. C. La loi des exposants donne exp(a − b) = exp(a) × exp(−b) = exp(a)/exp(b).

3. A. Posons t = x − 1. Quand x tend vers 1 par valeurs supérieures, t tend vers 0 par valeurs positives. Pour 0 < t < 1/e, ln(t) < −1, donc ln(t)/t < −1/t. La limite vaut −∞.

4. B. La fonction exponentielle est sa propre primitive. Son intégrale entre 0 et 1 vaut exp(1) − exp(0) = e − 1.

5. C. Les nombres 24 et −10 ont pour somme 14 et pour produit −240. Ainsi x² + 14x − 240 = (x + 24)(x − 10). Le produit s’annule en −24 et en 10.

6. A. Entre les deux racines, le premier facteur est positif et le second négatif. À l’extérieur, ils ont même signe. L’inégalité large inclut les deux racines. L’intervalle solution va donc de −24 à 10, bornes comprises.

## Exercice 2 · Probabilités · 5 points

1. Arbre pondéré. D désigne une anomalie comptable et D̄ son absence. À partir de chaque fournisseur, la probabilité de la branche D̄ se calcule en retranchant celle de D à 1.

- A (0,20) → D (0,01) ou D̄ (0,99).
- B (0,40) → D (0,02) ou D̄ (0,98).
- C (0,40) → D (0,015) ou D̄ (0,985).

2. Pour suivre la branche passant par A puis D, on multiplie les deux probabilités. P(A ∩ D) = P(A) × P(D sachant A) = 0,20 × 0,01 = 0,002.

3. Les fournisseurs forment une partition des livraisons. Les trois chemins vers D sont incompatibles et leurs probabilités s’additionnent.

P(D) = 0,20 × 0,01 + 0,40 × 0,02 + 0,40 × 0,015

P(D) = 0,002 + 0,008 + 0,006 = 0,016, soit 1,6 %.

4. Ici, « défectueux » désigne un lot présentant l’anomalie D. Parmi ces lots, la part provenant de B est P(B sachant D) = P(B ∩ D)/P(D) = 0,008/0,016 = 0,5. Sur 1 000 lots suivant ces proportions, 16 auraient une anomalie et 8 de ces 16 proviendraient de B.

## Problème · Partie A · Étude de g

Le problème vaut 12 points au total. Dans les trois parties, le domaine correct est x > 0. Certaines lignes du sujet incluent 0 par erreur, alors que ln(0) n’existe pas.

1. Pour g(x) = x − 2 + 2 ln(x), on obtient g′(x) = 1 + 2/x = (x + 2)/x.

2. Le numérateur et le dénominateur sont strictement positifs. La fonction g est donc strictement croissante. En 0 à droite, le logarithme tend vers −∞ tandis que x − 2 tend vers −2. En +∞, les deux termes tendent vers +∞.

Tableau de variation de g :

| x | 0 à droite | α | +∞ |
|---|---|---|---|
| g′ | + | + | + |
| g | −∞ | ↗ 0 | ↗ +∞ |

3. On calcule g(1,3) ≈ −0,17527 et g(1,4) ≈ 0,07294. Par continuité, g s’annule entre 1,3 et 1,4. Sa stricte croissance garantit l’unicité de la solution α. Par dichotomie, α ≈ 1,370154.

Si 0 < x < α, alors g(x) < g(α) = 0. Si x > α, alors g(x) > g(α) = 0. La seconde inégalité du sujet contient une erreur de signe. On le vérifie aussi avec g(2) = 2 ln(2) > 0.

## Problème · Partie B · Étude de f

1.a. Écrivons f(x) = (1 − 2/x) ln(x). Quand x tend vers 0 à droite, les deux facteurs tendent vers −∞. Leur produit tend vers +∞. L’axe des ordonnées, d’équation x = 0, est une asymptote verticale.

1.b. En +∞, le premier facteur tend vers 1 et ln(x) tend vers +∞. Ainsi f(x) tend vers +∞.

2.a. La dérivée de 1 − 2/x vaut 2/x². En dérivant le produit, on trouve :

f′(x) = 2 ln(x)/x² + (1 − 2/x)/x

f′(x) = (2 ln(x) + x − 2)/x² = g(x)/x².

2.b. Puisque x² > 0, f′ a le signe de g. La fonction f décroît jusqu’à α puis croît. Comme g(α) = 0, on a ln(α) = (2 − α)/2. Le minimum vaut f(α) = −(α − 2)²/(2α) ≈ −0,14477.

| x | 0 à droite | α | +∞ |
|---|---|---|---|
| f′ | − | 0 | + |
| f | +∞ | ↘ −0,14477 environ | ↗ +∞ |

3.a. Sur le domaine, f(x) = 0 équivaut à (x − 2) ln(x) = 0. On obtient x = 2 ou ln(x) = 0, soit x = 1. Les points cherchés sont (1 ; 0) et (2 ; 0).

3.b. Prendre 2 cm pour une unité sur chaque axe. Placer les deux intersections et le minimum M(1,370 ; −0,145), où la tangente est horizontale. Le minimum se situe environ 2,9 mm sous l’axe des abscisses. Ajouter les points suivants, puis tracer une courbe régulière respectant les variations et l’asymptote.

| x | 0,5 | 0,75 | 1,2 | 1,6 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|---|
| f(x) | 2,079 | 0,479 | −0,122 | −0,118 | 0,366 | 0,693 | 0,966 |

![Courbe de f et domaine compris entre 1 et e](corrige_g2_2026.svg)

## Problème · Partie C · Primitive et aire

1. Pour F(x) = x ln(x) − x − (ln(x))², la règle du produit donne :

F′(x) = ln(x) + 1 − 1 − 2 ln(x)/x = (1 − 2/x) ln(x) = f(x).

Ainsi F est bien une primitive de f pour x > 0.

2. Entre 1 et e, le logarithme est positif ou nul. Le facteur x − 2 change de signe en 2. La courbe passe sous l’axe de 1 à 2 puis au-dessus de 2 à e. Il faut donc additionner les deux aires positives.

En unités d’aire, on obtient F(1) − F(2) + F(e) − F(2).

Or F(1) = −1, F(2) = 2 ln(2) − 2 − (ln(2))² et F(e) = e − e − 1 = −1.

Chaque partie a donc pour aire 1 − 2 ln(2) + (ln(2))² = (1 − ln(2))². Une unité d’aire vaut 2 cm × 2 cm = 4 cm².

Aire totale = 8(1 − ln(2))² cm² ≈ 0,7533 cm².

Contrôle : l’intégrale signée entre 1 et e vaut F(e) − F(1) = 0. Les deux portions ont la même aire et se trouvent de part et d’autre de l’axe. Leur somme géométrique est strictement positive.
