# Relecture ciblée des humanités, des langues et des activités artistiques et sportives

Le contrôle porte sur **109 activités** issues de sept fichiers sources. Il a examiné les consignes, les exemples, les réponses attendues et les justifications. Les contrôles automatiques vérifient la structure et l’assemblage. La validation des contenus par des enseignants ivoiriens reste à effectuer.

- 73 capsules dans `content/revisions/{langues,lettres,histoire,arts}.txt`.
- 36 ateliers dans `content/additions/{langues,lettres,arts}.txt`.

Les 52 leçons initiales, la banque complémentaire `content/ateliers.json`, les 28 fiches `content/histoire.tsv` et les supports générés restent hors de cette revue. Pour retrouver une page, utiliser [l’index DPFC](../content/dpfc/README.md). La mention d’une page situe le thème d’étude. Les explications, situations et questions ont été rédigées pour l’application.

## Corrigés déplacés par la présentation des choix

L’assemblage des QCM varie la position de la bonne réponse. Cinq corrigés annonçaient explicitement la première option alors que le lecteur recevait une autre position. Les justifications citent désormais le contenu pertinent.

| Activité | Position observée avant correction | Repère conservé dans le corrigé |
| --- | --- | --- |
| D14-P16-01 | 2 | L’imagination du lecteur |
| D17-P05-01 | 3 | La liberté et la promesse |
| D17-P07-03 | 3 | Le choix de la vitesse comme finalité |
| Étalonner la course d’élan sur papier | 2 | L’étendue de 9, 10, 11 vaut 2 cm |
| Lire le surnombre au handball | 2 | La disponibilité de C et la ligne de passe |

Les formulations qui dépendaient de l’ordre affiché ont également été retirées dans les exemples de superlatif, conseil en espagnol, dissertation littéraire, camaïeu, jardin, sensible et lied. Plusieurs questions des capsules apparaissent dès la première étape, avant l’exemple. Elles précisent désormais le passage, les chiffres ou la situation nécessaires à leur compréhension.

## Périmètre par discipline

| Discipline | Capsules | Ateliers | Contrôle ciblé et réserve |
| --- | ---: | ---: | --- |
| Français | 9 | 4 | Préservation de la restriction « seule » dans le résumé de D14-P16-01. Retrait de l’hypothèse d’un don dans la brève de Daloa, le scénario ne précisait pas le mode d’acquisition. Les dissertations et commentaires libres nécessitent une correction argumentée. |
| Anglais | 10 | 4 | Condition d’emploi de *did* précisée pour distinguer les questions portant sur le sujet. La réponse courte sur la cause est cadrée par trois connecteurs pour éviter plusieurs réponses valables. L’écoute dépend encore de la lecture par un partenaire. |
| Espagnol | 4 | 4 | Vérification des accords de *estar* et *gustar*, du subjonctif après souhait et dans la temporelle future. Consignes à trous homogénéisées en espagnol. L’application doit conserver les accents, notamment pour différencier *llegue* et *llegué*. |
| Allemand | 6 | 4 | Précision de la personne grammaticale pour *hatte* et du registre écrit standard pour *weil*. Les ateliers « Im Restaurant » et « Medien und Kultur » du parcours BAC annoncent désormais qu’ils reprennent des acquis de seconde et de première, respectivement D01 p. 9 et 13. La progression terminale figure p. 15–17. |
| Histoire-Géographie | 7 | 0 | Distinction des millésimes et des durées exactes pour la frise 1945–1963. Clarification de la référence aux accords d’Évian et des choix de comparaison. Les exemples chiffrés sont des exercices de méthode. Les données économiques nationales contemporaines demanderaient une source datée. |
| EDHC | 6 | 4 | Vérification des calculs de prêts, recettes, suffrages et pertes d’eau. La règle sur les bulletins blancs accompagne la question du scrutin fictif. Les cas scolaires n’établissent aucune règle juridique générale. Faire confirmer les procédures de signalement par l’établissement. |
| Philosophie | 8 | 4 | Le cas du gardien explicite la réflexion préalable à une décision rapide. Une hausse de production ne prouve plus à elle seule une hausse de capacité. L’exemple du temps gagné distingue le bénéfice technique du bonheur déclaré. Les objections et plans des élèves restent à discuter en classe. |
| Arts plastiques | 6 | 4 | Distinction de l’ancrage et du relais, de la variation de valeur et du changement de teinte. Les questions sur l’affiche et le cartel reprennent le contexte utile. La réalisation visuelle et les rapprochements avec des œuvres demandent une appréciation sur pièces. |
| Éducation musicale | 4 | 4 | Contrôle des durées en doubles croches et à 6/8, de la sensible en mineur harmonique et du rapport entre poème, voix et piano. Les exemples écrits n’évaluent ni l’intonation ni la reconnaissance à l’écoute. |
| EPS | 13 | 4 | Contrôle des distances cumulées, des temps intermédiaires, des étendues et de l’ordre des appuis. En gymnastique, la pause observée relie bien l’équilibre au saut. Les calendriers DPFC D08 p. 7 et D09 p. 2 sont des exemples. Les prestations motrices requièrent une séance encadrée. |

## Contrôles effectués

L’assemblage a été exécuté en mémoire avec `content.build.collect()` et `content.extension.assemble()`. Pour chacune des 109 activités, le document a passé `server.validate`. La réponse donnée par `options[answer]` et le texte de correction ont été comparés aux champs du fichier source. Les 109 correspondances sont vérifiées. Le contrôle `git diff --check` a réussi sur les sept fichiers. Aucune compilation ni vérification d’affichage dans les lecteurs ne fait partie de cette relecture.
