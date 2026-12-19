# Contrôle des lettres, langues et disciplines générales du catalogue de 599 activités

## Périmètre et méthode

Le contrôle couvre **225 activités**, dont 241 QCM et 142 réponses courtes. Les cartes de rappel sont exclues du compte des questions. Les numéros ci-dessous suivent l’ordre du catalogue en mémoire après intégration des rattachements complémentaires. Le relevé repose sur les sorties de `release_lessons.collection()`, `tech_lessons.collection()` et `extension_lessons.collection()`, dans cet ordre.

| Discipline | Activités |
| --- | ---: |
| Français | 22 |
| Anglais | 23 |
| Espagnol | 17 |
| Allemand | 19 |
| Histoire-Géographie | 46 |
| EDHC | 17 |
| Philosophie | 19 |
| Arts plastiques | 19 |
| Éducation musicale | 17 |
| EPS | 26 |

La relecture a porté sur les couples question-réponse, puis sur les corrigés, exemples et supports nécessitant une vérification particulière. Le contrôle automatique a vérifié le schéma serveur des 225 documents, la présence des justifications, la validité des indices des QCM, les choix distincts et les clés de réponse courte non vides. Les trois tests de `python -m unittest content.test_extension_dpfc` réussissent après correction. Ils vérifient notamment les cartes après permutation et les réponses courtes de ce lot.

## Corrections intégrées aux sources

Les quatre modifications concernent [les activités générales](../content/extension_dpfc.py). Aucune clé de réponse ne change.

| N° | Repère DPFC | Difficulté constatée et modification |
| --- | --- | --- |
| 391 | D12 p. 12 | Dans le résumé, « les élèves tardifs » perdait le quantificateur et pouvait suggérer un défaut de ponctualité. « Les nombreux élèves qui finissent tard » conserve le sens et la portée du texte. |
| 400 | D10 p. 5 | L’explication assimilait la finale de *cansadas* à la marque du féminin pluriel. Le modèle distingue maintenant *cansado → cansada → cansadas*. |
| 402 | D10 p. 11 | La consigne espagnole « para tú » a été remplacée par une indication explicite de la deuxième personne du singulier. L’élève choisit la forme de *revisar* après *te aconsejo que*. |
| 406 | D01 p. 16 | Deux interrogatives indirectes illustraient une leçon sur les relatives libres. Les nouveaux exemples opposent *wen* avec *einladen* et *wem* avec *helfen*. Dans la principale, la reprise *der* est sujet dans les deux cas. |

## Correspondance avec les progressions 2026–2027

Le croisement utilise la discipline, le niveau et l’URL complète avec le numéro de page de [l’index local](../content/dpfc/progression.json). Le relevé final dénombre 188 activités en correspondance directe et 37 en appui. Pour **223 activités**, toutes les références correspondent au triplet de l’index de troisième ou terminale. Deux autres activités mobilisent des acquis antérieurs. Quatre cas demandent une lecture distincte.

- Les n° 103 et 104, classés en appui au BAC, reprennent des acquis de seconde et première. Les pages 9 et 13 du PDF D01 font apparaître *Im Restaurant* et *Afrikas Bild in den Medien*. La révision du n° 406 s’appuie directement sur les relatives en *wer, wen, wem* de terminale, p. 16.
- Les n° 539 et 540 étaient initialement sans URL. Les pages 8 et 9 du PDF D15 justifient leur rattachement à la troisième. La première traite de l’accession de la Côte d’Ivoire à l’indépendance et la seconde des secteurs d’activité de l’économie ivoirienne. Les exercices portent respectivement sur les réformes de 1946 et 1956 avant l’indépendance de 1960, puis sur la culture du cacao, sa transformation et les services. Le contrôle en mémoire après intégration des [rattachements complémentaires](../content/dpfc/complements.json) confirme ces deux références.

Les sondages directs dans les PDF ont aussi confirmé les unités 4 et 6 de terminale A en anglais (D03 p. 7), les sentiments en troisième et le conseil en terminale en espagnol (D10 p. 5 et 11), la coopération UE/ACP en géographie (D15 p. 15), la valeur de la philosophie et le langage (D17 p. 5 et 8), Schubert et Berlioz (D06 p. 9). En EPS, les réponses « lancer de poids » et « saut en hauteur » des n° 291 et 297 correspondent aux calendriers donnés en exemple dans D08 p. 7 et D09 p. 2. Ces calendriers sont adaptables.

## Limites

Le rapprochement avec une page identifie le thème prévu. Il ne mesure ni la maîtrise de l’ensemble de la compétence ni la conformité aux modalités d’examen. Les PDF ont fait l’objet de vérifications ciblées. Les productions libres, l’oral, l’écoute musicale et les performances physiques demandent une appréciation en situation. Cette revue interne ne vaut pas visa de la DPFC. Elle ne vérifie ni le déploiement des textes modifiés ni leur affichage sur appareil.
