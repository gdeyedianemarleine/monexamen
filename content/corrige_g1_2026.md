# BAC G1 · Mathématiques · Côte d’Ivoire · Session 2026

**Corrigé pédagogique non officiel MISSION BEPC & BAC.** Cette proposition couvre les deux pages du sujet. Le document consulté (archive 28048) ne contient que les feuillets 1/5 et 2/5 du barème. Les points indiqués par exercice proviennent du sujet. Les explications et les calculs sont proposés pour la révision.

## Exercice 1 · QCM · 4 points

**Réponses à reporter sur la copie — 1 B, 2 A, 3 A, 4 B.**

1. **B, soit −2.** Un zéro de P est un nombre dont l’image vaut zéro. En remplaçant x par −2, on obtient P(−2) = −8 + 3 × 4 − 6 + 2 = 0.
2. **A, soit 2 et 3.** Multiplions l’équation par −1. Il vient x² − 5x + 6 = 0. Comme 2 + 3 = 5 et 2 × 3 = 6, on obtient (x − 2)(x − 3) = 0. Au moins un facteur doit s’annuler, donc x = 2 ou x = 3.
3. **A, soit 6.** Les cinq observations ont le même poids. La moyenne vaut (2 + 4 + 6 + 8 + 10)/5 = 30/5 = 6.
4. **B, tous les réels sauf −1.** Pour calculer (2x + 1)/(x + 1), il faut x + 1 ≠ 0, donc x ≠ −1. La valeur −1/2 annule le numérateur et donne une image égale à zéro. Elle est autorisée.

## Exercice 2 · Dossiers traités et primes · 8 points

### 1 a) Construire le nuage

L’abscisse x compte les dossiers. L’ordonnée y mesure la prime en **milliers de F CFA**. Un centimètre correspond à 10 dossiers sur l’axe horizontal et à 10 unités de y, soit 10 000 F CFA, sur l’axe vertical.

| x | y | Vers la droite depuis l’origine | Vers le haut |
|---|---|---|---|
| 25 | 10 | 2,5 cm | 1 cm |
| 35 | 20 | 3,5 cm | 2 cm |
| 50 | 30 | 5 cm | 3 cm |
| 60 | 40 | 6 cm | 4 cm |
| 80 | 50 | 8 cm | 5 cm |

Placer les cinq points sans les relier. Ce schéma permet de vérifier leur position relative. Utiliser les distances du tableau pour le tracé sur papier millimétré.

```text
 y (milliers de F CFA)
50 │                               ●
40 │                       ●
30 │                   ●
20 │             ●
10 │         ●
 0 └───┼───┼───┼───┼───┼───┼───┼───┼──→ x
      10  20  30  40  50  60  70  80   dossiers
```

### 1 b) Choisir un ajustement

Les points sont proches d’une même droite montante. **Un ajustement affine est raisonnable.** La prime tend à augmenter avec le nombre de dossiers.

### 2. Calculer le point moyen

Préparons aussi les produits et les carrés utiles aux questions suivantes.

| x | y | xy | x² |
|---|---|---|---|
| 25 | 10 | 250 | 625 |
| 35 | 20 | 700 | 1 225 |
| 50 | 30 | 1 500 | 2 500 |
| 60 | 40 | 2 400 | 3 600 |
| 80 | 50 | 4 000 | 6 400 |
| **250** | **150** | **8 550** | **14 350** |

La dernière ligne donne les sommes. On a x̄ = 250/5 = 50 et ȳ = 150/5 = 30. Le point moyen **G(50, 30)** coïncide ici avec le troisième point observé.

### 3. Justifier la covariance

On soustrait le produit des moyennes à la moyenne des produits.

Cov(X, Y) = 8 550/5 − 50 × 30 = 1 710 − 1 500 = **270**.

Le signe positif est cohérent avec la tendance croissante du nuage.

### 4. Calculer la variance de X

On soustrait le carré de la moyenne à la moyenne des carrés.

V(X) = 14 350/5 − 50² = 2 870 − 2 500 = **370**.

### 5. Trouver la droite de régression de y en x

Pour estimer la prime à partir du nombre de dossiers, on cherche une droite d’équation y = ax + b.

- La pente vaut a = Cov(X, Y)/V(X) = 270/370 = 27/37 ≈ 0,73.
- La droite passe par G. On impose donc 30 = 50a + b, d’où b = 30 − 50 × 27/37 = −240/37 ≈ −6,49.

L’équation exacte est **y = (27x − 240)/37**. En retenant la pente arrondie 0,73 puis en calculant b pour conserver le passage par G, on obtient 30 − 0,73 × 50 = −6,5. On retrouve ainsi le modèle approché demandé, **y = 0,73x − 6,5**.

### 6. Estimer la prime pour 100 dossiers

Avec l’équation donnée dans le sujet, y = 0,73 × 100 − 6,5 = 73 − 6,5 = 66,5. Chaque unité représente 1 000 F CFA. La prime estimée vaut donc **66 500 F CFA**.

Avec les coefficients exacts, on trouve 2 460/37 milliers de F CFA, soit environ 66 486 F CFA. Le petit écart vient des arrondis. Comme 100 dépasse le maximum observé de 80 dossiers, cette estimation suppose que la tendance se prolonge.

## Problème · Bénéfice quotidien du minicar · 8 points

Le modèle B(x) = −2x³ + 30x² − 500 exprime le bénéfice en **centaines de F CFA**. Le nombre x de voyages est compris entre 0 et 50.

### 1 a) Calculer les valeurs aux bornes

- B(0) = −2 × 0³ + 30 × 0² − 500 = **−500**.
- B(50) = −2 × 125 000 + 30 × 2 500 − 500 = −250 000 + 75 000 − 500 = **−175 500**.

### 1 b) Interpréter les résultats

Un bénéfice négatif correspond à une perte. On multiplie les montants par 100 pour les exprimer en F CFA. Selon le modèle, sans voyage la perte quotidienne est de **50 000 F CFA**. Pour 50 voyages, elle atteint **17 550 000 F CFA**.

### 2 a) Dériver la fonction

La dérivée de x³ est 3x², celle de x² est 2x et celle d’une constante est nulle. On obtient donc

**B′(x) = −6x² + 60x = 6x(10 − x).**

### 2 b) Étudier les variations

La dérivée s’annule pour x = 0 et x = 10. Quand x est strictement positif, le facteur 6x est positif. Le signe de la dérivée dépend alors de 10 − x. Il est positif entre 0 et 10, puis négatif après 10 jusqu’à 50 inclus.

Au changement de signe, B(10) = −2 × 1 000 + 30 × 100 − 500 = −2 000 + 3 000 − 500 = 500.

| x | 0 | Entre 0 et 10 | 10 | Entre 10 et 50 | 50 |
|---|---|---|---|---|---|
| B′(x) | 0 | + | 0 | − | − |
| B(x) | −500 | ↗ | 500 | ↘ | −175 500 |

Le bénéfice croît strictement de 0 à 10 voyages, puis décroît strictement de 10 à 50 voyages.

### 3 a) Déterminer le nombre optimal de voyages

La dérivée passe du signe positif au signe négatif en 10. Le tableau confirme que B(10) est la plus grande valeur sur tout l’intervalle. Comme 10 est entier, cet optimum est réalisable avec **10 voyages par jour**.

### 3 b) Convertir le bénéfice maximal

B(10) vaut 500 centaines de F CFA. Le bénéfice quotidien maximal est donc **500 × 100 = 50 000 F CFA**.
