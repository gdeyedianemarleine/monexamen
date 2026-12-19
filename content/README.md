# Bibliothèque de travail pour la relecture

Les 52 ateliers originaux proposent un parcours de révision dans 13 disciplines. Chaque atelier autonome contient une situation, un objectif, des prérequis, une découverte, un cours, un exemple, une carte mémoire, un exercice guidé, une application, une synthèse, deux questions corrigées, une remédiation et un prolongement.

Les niveaux proposés servent à organiser les essais. La répartition retenue donne quatre ateliers d’EDHC au BEPC, quatre de philosophie au BAC et deux par niveau pour chacune des onze autres disciplines. La présence d’une discipline dans le catalogue ne détermine aucune obligation d’examen. Les situations de simulation et les données fictives ne sont pas des annales.

Le fichier [couverture.csv](couverture.csv) inventorie les leçons et compétences produites. Pour établir le taux de couverture du programme, une équipe pédagogique doit encore comparer cet inventaire à la progression officielle par année, série, langue vivante et option, vérifier les exemples et corrigés et valider chaque rattachement. Conserver les décisions de relecture dans un document séparé, car la génération remplace cet inventaire.

## Maintenance

Dans les fichiers numérotés, une ligne vide sépare les leçons. Le premier champ de l’en-tête reprend le rang de la discipline dans le registre web. Chaque texte suit le découpage de la fonction `lesson` dans [build.py](build.py). Dans un QCM source, écrire la question, la réponse exacte, deux distracteurs puis la justification, séparés par des barres verticales. Le générateur varie la position de la réponse correcte. La réponse courte exige un seul mot ou nombre.

Depuis la racine du dépôt, avec Python 3.12, exécuter les commandes suivantes.

```sh
python3 content/build.py
python3 -m unittest content.test_content -v
python3 prepare.py
```

Le premier script reconstruit le tableau de documents v1 `content/lessons.json` et la matrice CSV. Le dernier enrichit le catalogue local avec les simulations et les questions du cahier. Garder les titres de référence en accord avec `prepare.py` et `content/ateliers.json`. Pour un import manuel du studio qui attend un document, extraire une leçon du tableau.
