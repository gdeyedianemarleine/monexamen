# Contrôle des activités scientifiques du catalogue de 599 activités

Le contrôle porte sur les trois disciplines ci-dessous, y compris les exercices mathématiques transversaux GC2. Les matières techniques intitulées « Physique appliquée », « Électrotechnique » ou « Électronique » relèvent d’un autre périmètre.

| Discipline | Activités | QCM | Réponses courtes | Groupes de progression |
|---|---:|---:|---:|---:|
| Mathématiques | 122 | 124 | 75 | 47 |
| Physique-Chimie | 72 | 123 | 55 | 18 |
| Sciences de la Vie et de la Terre | 39 | 41 | 18 | 19 |
| Total | 233 | 288 | 148 | 84 |

## Références consultées

Les [sources DPFC 2026–2027](../content/dpfc/sources.csv) et les [regroupements de progression](../content/dpfc/progression.json) fournissent les intitulés et les niveaux. Les numéros ci-dessous désignent les pages PDF.

- D16, mathématiques, page 5 en troisième, pages 13 et 14 en terminales A1 et A2, pages 15 et 16 en C, page 17 en D.
- D18, physique-chimie, page 4 en troisième, pages 10 et 11 en C et D.
- D19, SVT, page 5 en troisième, pages 12 à 14 en A, C et D.

Les 18 activités scientifiques de `extension_dpfc.py` et `spec_sciences.py` font l’objet d’un rapprochement automatique du thème, du niveau, du périmètre de classe, de la page et du lien avec cet index. Les 84 révisions de base sont détaillées dans la [relecture scientifique antérieure](relecture-sciences.md). Un groupe peut réunir plusieurs leçons. Le nombre de groupes ne mesure donc pas le nombre de leçons intégralement enseignées. Le registre complémentaire rattache aussi 70 exercices scientifiques issus des supports à une page de la progression. Les 19 appuis GC2 restent sans référence de série vérifiée.

## Corrections apportées aux sources

Le tirage d’une question isolée dans un jeu ou une épreuve pouvait masquer l’hypothèse ou les mesures dont dépend la réponse. Les énoncés concernés reprennent désormais ces données. Les réponses attendues sont conservées.

- **Mathématiques.** Les questions de Thalès précisent la position des points. Les exercices sur la hauteur et les angles précisent le sommet de l’angle droit. Le cas d’un plan passant par le centre de la sphère est traité séparément, car le triangle formé avec le projeté orthogonal est alors dégénéré. La parabole est définie par y² = 8x dans les deux questions. Pour y = 12, x vaut 18.
- **Physique-Chimie.** Le sommet du projectile conserve une vitesse de 6 m/s en l’absence de frottement. Les questions d’optique précisent le modèle convergent. Le calcul du travail des frottements précise quelles forces travaillent. Le bilan 2 CuO + C → 2 Cu + CO₂ accompagne les deux questions de réduction. Le rapport stœchiométrique de l’estérification est explicité.
- **SVT.** Le gain de dioxygène est de 5 mL par 100 mL de sang dans l’exemple, soit 10 mL pour 200 mL. Le passage de 18 à 12 unités en trois minutes correspond à une consommation moyenne de 2 unités par minute. Les deux sols reçoivent chacun 100 mL et la différence des volumes encore présents après une heure vaut 78 − 54 = 24 mL. Cette observation ne permet pas à elle seule de conclure sur la fertilité.
- **Mathématiques appliquées.** Les exercices sur les visites et les ventes, les inscriptions aux ateliers, les coûts et les volumes reprennent leurs données dans les questions. Parmi les 50 inscriptions de l’après-midi, 12 concernent le dessin, soit 24 %.

## Rejouer les contrôles

Depuis la racine du dépôt, exécuter `python3 -m unittest content.test_controle_sciences content.test_extension_dpfc test_partiel_pc`. Ces onze tests n’écrivent aucun catalogue. Pour les premiers ateliers, le contrôle superpose les blocs des sources aux leçons préparées en gardant les questions additionnelles. Les remplacements de niveau et les extensions sont lus en mémoire.

Le contrôle vérifie les effectifs, les schémas et la présence des explications sur les 436 questions. Neuf questions sensibles font l’objet d’un contrôle ciblé de leurs données et réponses après mélange, en complément des tests du partiel et des références DPFC. Le contrôle ne constitue ni une démonstration indépendante de chaque solution, ni un visa pédagogique institutionnel. Toute correction des sources exige de renouveler les exports et empreintes au moment de la publication.
