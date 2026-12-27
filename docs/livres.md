# Livres de révision, examens et jeux chronométrés

**Aucun enseignant n’a encore relu ces livres.** Ce sont des textes originaux, sans visa ni agrément. Ils suivent l’ordre des [progressions DPFC 2026–2027](../content/dpfc/README.md) indexées dans le dépôt.

| Niveau | Matière | Chapitres | Exercices | Ateliers du Drive rattachés |
| --- | --- | ---: | ---: | ---: |
| BEPC | Allemand | 8 | 114 | 0 |
| BEPC | Anglais | 8 | 131 | 0 |
| BEPC | Arts plastiques | 6 | 76 | 0 |
| BEPC | EDHC | 10 | 153 | 0 |
| BEPC | EPS | 6 | 81 | 0 |
| BEPC | Espagnol | 8 | 121 | 0 |
| BEPC | Français | 13 | 193 | 0 |
| BEPC | Histoire-Géographie | 11 | 175 | 2 |
| BEPC | Mathématiques | 15 | 225 | 14 |
| BEPC | Physique-Chimie | 15 | 208 | 79 |
| BEPC | Sciences de la Vie et de la Terre | 10 | 145 | 4 |
| BEPC | Éducation musicale | 5 | 64 | 0 |
| BAC | Allemand | 7 | 105 | 0 |
| BAC | Anglais | 8 | 131 | 0 |
| BAC | Arts plastiques | 6 | 73 | 0 |
| BAC | EPS | 6 | 80 | 0 |
| BAC | Espagnol | 8 | 119 | 0 |
| BAC | Français | 14 | 184 | 0 |
| BAC | Histoire-Géographie | 13 | 205 | 0 |
| BAC | Mathématiques | 27 | 376 | 73 |
| BAC | Philosophie | 13 | 185 | 0 |
| BAC | Physique-Chimie | 28 | 397 | 104 |
| BAC | Sciences de la Vie et de la Terre | 20 | 292 | 0 |
| BAC | Éducation musicale | 6 | 75 | 0 |
| | **Total** | **271** | **3908** | **276** |

## Format

Un livre est un fichier JSON de `mobile/assets/livres/`, lu et validé par `mobile/lib/books_model.dart`. Chaque chapitre contient les habiletés, une situation d’apprentissage, le cours, un résumé, un glossaire, des exercices de trois niveaux et une situation d’évaluation sur 20. `test/books_content_test.dart` contrôle la structure, les références du programme, les leçons liées et les barèmes.

Les mêmes exercices alimentent le lecteur, les examens (`book_exam*.dart`) et les jeux (`book_games*.dart`). Une correction dans le livre corrige les trois.

## Sources

- Les habiletés ont été comparées aux [programmes éducatifs et guides d’exécution](https://dpfc-ci.net/documents/programmes-educatifs-et-guides-dexecution/programmes-educatifs-et-guides-dexecution-du-secondaire/) publiés par la DPFC. La comparaison a été faite par leçon, sans relecture d’enseignant. Aucun guide n’a été trouvé pour la physique-chimie de terminale A.
- La progression 2026–2027 décide des leçons. Quand un guide plus ancien la contredit, elle l’emporte. Les notions hors guide portent le titre « Pour aller plus loin ».
- Les durées et parties de l’examen blanc s’inspirent des [formats d’évaluation](https://dpfc-ci.net/documents/format-devaluations/) de la DPFC, quand un format existe.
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
