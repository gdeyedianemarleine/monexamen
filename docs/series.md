# Filtrer les révisions et les sujets par série

## Compléments 0.9

Le [registre supplémentaire](../content/technical.json) cible explicitement 12 leçons par série. Le catalogue public comprend désormais 375 révisions. Les séries B, F, F1, F2, F4 et GC2 ont chacune 71 entrées, soit 59 appuis communs et 12 compléments. F regroupe des bases techniques transversales. GC2 propose des mathématiques appliquées sans présumer de son intitulé officiel. Les sources, les thèmes et les limites sont décrits pour [B, F et F1](tech_b.md) ainsi que [F2, F4 et GC2](tech_gc.md). Les ajouts ne sont pas de nouvelles annales.

## Base de comparaison 0.8

Le [filtre Flutter](../mobile/lib/series.dart) sépare les 118 activités BEPC des 185 activités BAC du [registre MISSION](../content/release.json). Les 303 activités incluent les [douze versions recentrées](../content/recentrage.json). Les décomptes ci-dessous sont ceux du registre contrôlé. Le nombre affiché évolue avec les publications et les autres filtres.

| Choix BAC | Révisions avec série indiquée | Ressources sans série précisée | Total visible | Fiches d’annales |
| --- | ---: | ---: | ---: | ---: |
| A | 18 | 59 | 77 | 8 |
| A1 | 37 | 59 | 96 | 16 |
| A2 | 36 | 59 | 95 | 22 |
| B | 0 | 59 | 59 | 11 |
| C | 59 | 59 | 118 | 30 |
| D | 55 | 59 | 114 | 34 |
| E | 10 | 59 | 69 | 16 |
| F | 0 | 59 | 59 | 7 |
| F1 | 0 | 59 | 59 | 7 |
| F2 | 0 | 59 | 59 | 9 |
| F4 | 0 | 59 | 59 | 7 |
| GC2 | 0 | 59 | 59 | 0 |

Chaque activité peut apparaître dans plusieurs vues. Les 59 ressources communes permettent de travailler l’histoire-géographie, l’allemand et l’espagnol, les arts plastiques, la musique et l’EPS selon les enseignements suivis. Deux activités d’allemand réactivent des acquis de seconde et de première. « Commun » indique seulement qu’aucune série n’est précisée dans la page source. Ce critère est indépendant du statut éditorial « direct » ou « appui ».

**Limites des filières techniques.** Les progressions examinées ne permettent pas d’attribuer des cours spécialisés à B, F, F1, F2, F4 ou GC2. Ces filtres donnent accès aux seules ressources communes. La série E ajoute les dix activités reliées aux pages de philosophie C-D-E. Aucune équivalence des programmes scientifiques C, D et E n’est présumée.

## Règles et preuves

- `matchesSeries(row, exam, series)` lit `content.level` et les pages des documents 2026–2027 de `ref.urls`. Une page identifiée suffit. Le résultat demeure identique après tri, recherche ou pagination. Les titres servent au contrôle du registre dans les tests. Les liens absents, inconnus et les rapprochements `non_repere` restent consultables sans choix de série.
- Pour les cours, les pages « Terminale A » servent au groupe A et aux sous-séries A1 et A2. Les pages qui distinguent A1 et A2 restent dans ces sélections précises. Par exemple, les mathématiques A1 et A2 renvoient aux pages 13 et 14 de D16. Le filtre A ne mélange donc pas les deux progressions. La [table des niveaux et séries](../content/dpfc/README.md) et les [URL des PDF](../content/dpfc/sources.json) détaillent les références.
- `matchesPaper(paper, exam, series)` utilise strictement la série portée par chaque fiche. Une annale imprimée « F » se retrouve sous F. Chaque série attestée pour un sujet collectif dispose de sa propre fiche. Le [catalogue public](../mobile/assets/epreuves.json) comporte aussi des formats et des exemples. Seules les fiches `kind == 'annale'` sont comptées ici, dont 64 au BEPC. Une fiche peut correspondre à l’un des choix d’une épreuve.
- La chaîne vide enlève le filtre correspondant. Un choix de série seul cible le BAC. Un choix explicite du BEPC ignore toute série résiduelle. Le choix « Non précisée » concerne exclusivement les références d’épreuves.

## Reproduire le contrôle

Depuis le dossier `mobile`, exécuter `flutter test --no-pub test/series_test.dart` après installation des dépendances. Le [test](../mobile/test/series_test.dart) rapproche les 303 titres des niveaux, des périmètres du catalogue pédagogique et des douze substitutions. Il contrôle aussi l’absence de déduction par préfixe pour les épreuves. En cas de nouvelle progression annuelle, vérifier les pages de chaque PDF avant de compléter la table des sources dans le filtre.
