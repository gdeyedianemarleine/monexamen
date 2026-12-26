# Livres de révision, examens et jeux chronométrés

**Aucun enseignant n’a encore relu ces livres.** Ce sont des textes originaux, sans visa ni agrément. Ils suivent l’ordre des [progressions DPFC 2026–2027](../content/dpfc/README.md) indexées dans le dépôt.

| Niveau | Matière | Chapitres | Exercices | Ateliers du Drive rattachés |
| --- | --- | ---: | ---: | ---: |
| BEPC | Allemand | 8 | 104 | 0 |
| BEPC | Anglais | 8 | 103 | 0 |
| BEPC | Arts plastiques | 6 | 66 | 0 |
| BEPC | EDHC | 10 | 125 | 0 |
| BEPC | EPS | 6 | 66 | 0 |
| BEPC | Espagnol | 8 | 104 | 0 |
| BEPC | Français | 12 | 148 | 0 |
| BEPC | Histoire-Géographie | 11 | 140 | 2 |
| BEPC | Mathématiques | 15 | 193 | 14 |
| BEPC | Physique-Chimie | 15 | 208 | 79 |
| BEPC | Sciences de la Vie et de la Terre | 10 | 120 | 4 |
| BEPC | Éducation musicale | 5 | 56 | 0 |
| BAC | Allemand | 7 | 91 | 0 |
| BAC | Anglais | 8 | 104 | 0 |
| BAC | Arts plastiques | 6 | 66 | 0 |
| BAC | EPS | 6 | 66 | 0 |
| BAC | Espagnol | 8 | 104 | 0 |
| BAC | Français | 12 | 144 | 0 |
| BAC | Histoire-Géographie | 13 | 168 | 0 |
| BAC | Mathématiques | 27 | 331 | 73 |
| BAC | Philosophie | 13 | 156 | 0 |
| BAC | Physique-Chimie | 28 | 336 | 104 |
| BAC | Sciences de la Vie et de la Terre | 18 | 229 | 0 |
| BAC | Éducation musicale | 6 | 66 | 0 |
| | **Total** | **266** | **3294** | **276** |

## Format

Un livre est un fichier JSON de `mobile/assets/livres/`, lu et validé par `mobile/lib/books_model.dart`. Chaque chapitre contient les habiletés, une situation d’apprentissage, le cours, un résumé, un glossaire, des exercices de trois niveaux et une situation d’évaluation sur 20. `test/books_content_test.dart` contrôle la structure, les références du programme, les leçons liées et les barèmes.

Les mêmes exercices alimentent le lecteur, les examens (`book_exam*.dart`) et les jeux (`book_games*.dart`). Une correction dans le livre corrige les trois.

## Sources

- Le programme éducatif et guide d’exécution de physique-chimie de troisième, présent dans le Drive, a servi à vérifier les habiletés de ce livre. Aucun autre guide n’a été consulté.
- Les ateliers issus du Drive complètent les chapitres. Le robot peut en retirer : un atelier absent est ignoré.
- Les faits d’histoire, de droit, de santé, de sport et de culture ont été rédigés sans consultation systématique d’une source.

## Relecture à prévoir

| Livre | Points prioritaires |
| --- | --- |
| SVT, EDHC, EPS | VIH et dépistage, contraception, grossesses précoces, premiers secours |
| Histoire-Géographie, EDHC | Dates, bilans humains, institutions ivoiriennes, CEDEAO, chiffres économiques |
| Philosophie, Français | Thèses et œuvres citées, longueur du résumé |
| Langues | Grammaire de terminale, variantes acceptées dans les réponses à compléter |
| Arts, musique | Générations ébrié, vocabulaire baoulé, masques, hymne |
| Physique-Chimie | Conventions de signe, pH des cultures, cas limites des formules de pH |
| Mathématiques | Profondeur par série, moindres carrés et loi binomiale en série A |

## Publication

| Version | Livres, examens et jeux tirés des livres |
| --- | --- |
| Android, connectée ou hors ligne | Inclus |
| Site public | Retirés par `ops/web_release.py`, en attente de relecture |

Pour les publier sur le site, retirer `livres` de la liste d’exclusion, adapter le contrôle des fichiers JSON du même script et mettre `booksHeld` à `false` dans `mobile/lib/api_config.dart`.

## Limites

- La progression embarquée ne cite pas la série E en mathématiques et en physique-chimie. L’application le signale et propose de réviser avec le livre d’une autre série.
- Les matières techniques gardent leurs leçons, sans livre.
- L’examen blanc prend par défaut la durée du format publié par la DPFC quand il existe (`mobile/lib/book_exam_formats.dart`) : matières du BEPC sauf EPS, et mathématiques au BAC en séries A1, A2, C et D. Il en suit les exercices et les points en mathématiques, et au BEPC en physique-chimie et en SVT. Ailleurs, il garde la composition habituelle et dit ce qui manque. Les autres durées sont des choix d’entraînement. Ce ne sont pas des sujets officiels.
- La partie rédigée est auto-évaluée et n’entre pas dans le résultat enregistré.
