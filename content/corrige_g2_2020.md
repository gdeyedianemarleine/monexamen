# BAC G2 · Côte d’Ivoire · Mathématiques 2020

Corrigé pédagogique MISSION non officiel. Durée de l’épreuve 3 h, coefficient 4. Les calculs sont repris à partir des deux pages du sujet. L’exercice 2 comporte des consignes d’arrondi contradictoires. Le problème comporte une erreur de signe à la question B.2.b.

## Exercice 1 · Amortissements de la coopérative

**1. Nombre de versements.** La moyenne des termes d’une suite arithmétique finie vaut la demi-somme de ses termes extrêmes. Chaque amortissement vaut donc en moyenne 2 950 000 / 2 = 1 475 000 F CFA.

La dette est égale à n fois cette moyenne. Il faut n = 16 225 000 / 1 475 000 = **11 amortissements**.

**2. Raison.** L’avant-dernier versement est A₁₀. Entre A₂ et A₁₀, il y a 10 − 2 = 8 augmentations. Ainsi A₁₀ − A₂ = 8r = 1 600 000. On obtient **r = 200 000 F CFA**.

**3. Premier versement.** A₁₁ = A₁ + 10r. La somme A₁ + A₁₁ = 2 950 000 donne 2A₁ + 2 000 000 = 2 950 000. D’où **A₁ = 475 000 F CFA**.

**4. Tableau.** Au rang k, on applique Aₖ = 475 000 + (k − 1) × 200 000.

| Année | Amortissement en F CFA |
|---:|---:|
| 1 | 475 000 |
| 2 | 675 000 |
| 3 | 875 000 |
| 4 | 1 075 000 |
| 5 | 1 275 000 |
| 6 | 1 475 000 |
| 7 | 1 675 000 |
| 8 | 1 875 000 |
| 9 | 2 075 000 |
| 10 | 2 275 000 |
| 11 | 2 475 000 |

Contrôle par regroupement des extrêmes. Cinq paires de 2 950 000 F et le terme central de 1 475 000 F donnent bien 16 225 000 F.

## Exercice 2 · Ressources liées à la production de bois

**1.a. Nuage.** Le rang x = 1 correspond à 2012. L’ordonnée y s’exprime en milliards de F CFA. L’origine graphique imposée est le point (1 ; 150). Depuis ce point, reporter x − 1 cm à droite et (y − 150) / 25 cm vers le haut. Placer les six points sans les relier.

| x | y | Décalage horizontal en cm | Hauteur en cm |
|---:|---:|---:|---:|
| 1 | 380 | 0 | 9,20 |
| 2 | 365 | 1 | 8,60 |
| 3 | 340 | 2 | 7,60 |
| 4 | 315 | 3 | 6,60 |
| 5 | 297,5 | 4 | 5,90 |
| 6 | 272 | 5 | 4,88 |

**1.b. Point moyen.** Les sommes valent Σx = 21 et Σy = 1 969,5. Les moyennes sont x̄ = 21/6 = 3,5 et ȳ = 1 969,5/6 = 328,25. Placer **G(3,5 ; 328,25)** à 2,50 cm à droite et 7,13 cm au-dessus de l’origine graphique.

**2.a. Variances et covariance.** En additionnant les carrés et les produits colonne par colonne, on obtient Σx² = 91, Σy² = 654 940,25 et Σxy = 6 509,5. Le diviseur est l’effectif 6.

- V(X) = 91/6 − 3,5² = 35/12 ≈ **2,92**.
- V(Y) = 654 940,25/6 − 328,25² = 67 615/48 ≈ **1 408,65**.
- Cov(X,Y) = 6 509,5/6 − 3,5 × 328,25 = −1 535/24 ≈ **−63,96**.

**2.b. Corrélation.** r = Cov(X,Y) / √[V(X)V(Y)] ≈ −0,997821, soit **−1,00** au centième. La valeur avant arrondi est strictement supérieure à −1.

**2.c. Choix du modèle.** Le nuage est presque aligné et décroissant. La proximité de r avec −1 justifie un ajustement affine sur cette période.

**3.a. Droite de régression.** Pour ŷ = ax + b, les moindres carrés donnent a = Cov(X,Y)/V(X) et b = ȳ − ax̄.

Avec les valeurs exactes, a = (−1 535/24)/(35/12) = −307/14 et b = 328,25 + (307/14) × 3,5 = 405. La droite exacte est donc **ŷ = −(307/14)x + 405**. Au centième, les coefficients sont −21,93 et 405,00.

L’équation imprimée s’explique par des arrondis intermédiaires. En utilisant −63,96 / 2,92, on obtient a ≈ −21,90. Avec cette pente arrondie, b = 328,25 + 21,90 × 3,5 = 404,90. On retrouve **ŷ = −21,90x + 404,90**. Si l’on applique plutôt la mention « à l’unité » du sujet, les coefficients entiers sont −22 et 405.

**3.b. Estimation en 2018.** Le rang est x = 2018 − 2011 = 7. Avec la droite imprimée, ŷ = −21,90 × 7 + 404,90 = **251,60 milliards de F CFA**. Le calcul sans arrondis intermédiaires donne 251,50 milliards. La droite aux coefficients entiers donne 251 milliards. Ce sont des extrapolations.

## Problème · Partie A · Étude de g

On considère g(x) = 2x − 2 + eˣ.

**1.a. Limites.** En −∞, eˣ tend vers 0 tandis que 2x − 2 tend vers −∞. Ainsi g tend vers −∞. En +∞, les deux termes tendent vers +∞, donc g tend vers +∞.

**1.b et 1.c. Dérivée et variations.** g′(x) = 2 + eˣ > 0 pour tout réel x. La fonction est strictement croissante.

| x | −∞ | α | +∞ |
|---|---:|---:|---:|
| g′ | + | + | + |
| g | −∞ ↗ | 0 | ↗ +∞ |

**2.a. Existence et unicité.** La fonction g est continue sur ℝ. Ses limites de signes opposés assurent par le théorème des valeurs intermédiaires l’existence d’un zéro α. La stricte croissance assure son unicité.

**2.b. Encadrement.** g(0,31) ≈ −0,016575 et g(0,32) ≈ 0,017128. Donc **0,31 < α < 0,32**. On trouve α ≈ 0,314923.

**2.c. Signe.** Par croissance, g(x) < 0 pour x < α, g(α) = 0 et g(x) > 0 pour x > α.

## Problème · Partie B · Courbe et aire

On étudie f(x) = x e⁻ˣ − x/2 + 1 et la droite Δ d’équation y = 1 − x/2.

**1.a. Limites.** En −∞, écrire f(x) = x(e⁻ˣ − 1/2) + 1. Le facteur entre parenthèses tend vers +∞ et x vers −∞, donc f tend vers −∞. En +∞, x/eˣ tend vers 0 par croissance comparée et 1 − x/2 tend vers −∞. Ainsi f tend aussi vers −∞.

**1.b et 1.c. Asymptote et position.** La différence f(x) − (1 − x/2) = x e⁻ˣ tend vers 0 en +∞. La droite Δ est donc asymptote en +∞. Cette différence a le signe de x. La courbe est sous Δ pour x < 0, la coupe en (0 ; 1), puis se trouve au-dessus pour x > 0.

**2.a et 2.b. Dérivée.** La dérivée du produit x e⁻ˣ est e⁻ˣ − x e⁻ˣ. Il vient

f′(x) = (1 − x)e⁻ˣ − 1/2 = (2 − 2x − eˣ)/(2eˣ) = **−g(x)/(2eˣ)**.

Le signe moins manque sur le sujet. Pour le vérifier, f′(0) = 1/2 alors que g(0)/2 = −1/2.

**2.c. Variations.** Le dénominateur est positif, donc f′ a le signe opposé à g. La courbe atteint son maximum en α, avec f(α) ≈ 1,07238.

| x | −∞ | α | +∞ |
|---|---:|---:|---:|
| f′ | + | 0 | − |
| f | −∞ ↗ | 1,07238 environ | ↘ −∞ |

**3.a. Valeurs au dixième.** Par exemple, f(−1) = −e + 1,5 ≈ −1,218, soit −1,2.

| x | −1,5 | −1 | −0,68 | 0 | 0,30 | 1 | 2,43 | 4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| f(x) | −5,0 | −1,2 | 0,0 | 1,0 | 1,1 | 0,9 | 0,0 | −0,9 |

**3.b. Construction.** Prendre 2 cm par unité sur chaque axe. Tracer Δ par (0 ; 1) et (2 ; 0). Placer les points du tableau et le maximum (0,315 ; 1,072) avec sa tangente horizontale. Tracer la branche croissante puis la branche décroissante qui se rapproche de Δ par-dessus à droite. Les zéros lus au voisinage de −0,68 et 2,43 sont approchés.

**4. Aire.** Entre x = 0 et x = 1, la courbe est au-dessus de Δ. Hachurer la zone entre les deux tracés. L’aire en unités d’aire est l’intégrale de x e⁻ˣ sur [0 ; 1]. Une primitive est F(x) = −(x + 1)e⁻ˣ, car F′(x) = −e⁻ˣ + (x + 1)e⁻ˣ.

F(1) − F(0) = 1 − 2/e. Chaque unité d’aire représente 2 × 2 = 4 cm². L’aire cherchée est donc **4(1 − 2/e) cm² ≈ 1,06 cm²**.
