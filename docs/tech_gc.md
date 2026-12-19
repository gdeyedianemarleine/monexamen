# Ateliers F2, F4 et appui transversal GC2

Les 36 leçons de [tech_gc.py](../content/tech_gc.py) sont des entraînements originaux. Chacune propose une situation, une compétence, une explication, un exemple résolu, un QCM et une réponse courte avec corrections, une carte de rappel et une synthèse. Le champ `ref.urls` pointe vers le chapitre consulté. Les données des exercices sont fictives. Ces ressources ne constituent ni une progression exhaustive ni une validation de la DPFC.

La [présentation du METFPA](https://formation-professionnelle.gouv.ci/wp-content/uploads/2021/12/enseignement-technique.png) rattache F2 à l’électronique et F4 au génie civil dans l’historique du lycée technique de Bouaké. Sa section 2 ne permet pas d’identifier GC2. Voir [les vérifications effectuées](gc2.md). Le filtre GC2 propose donc uniquement des mathématiques transversales, sans équivalence supposée avec G2 ou F4. Il faudra une référence institutionnelle précisant le diplôme avant de proposer une spécialité.

## Progression proposée et références

- **F2** — Diviseur, charge RC et filtrage, puis cinq montages à amplificateur opérationnel, redressement, commutation et deux séances de conversion numérique. Référence anglophone [All About Circuits, Electronics Textbook](https://www.allaboutcircuits.com/textbook/). Les modèles simplifiés servent aux calculs sur papier.
- **F4** — Dix ateliers de terrain et de lecture de plans inspirés des méthodes du [manuel de topographie de la FAO](https://www.fao.org/fishery/static/FAO_Training/FAO_Training/General/x6707f/x6707f00.htm), chapitres 2 à 4 et 7 à 10. Deux métrés appliquent les volumes de [Math for Trades, volume 2](https://opentextbc.ca/mathfortrades2/). Les tolérances données sont propres aux exercices. Aucun dimensionnement de structure.
- **GC2** — Sept ateliers de calcul professionnel d’après [Math for Trades, volume 1](https://opentextbc.ca/mathfortrades1/) et le volume 2, puis cinq séances de statistique descriptive et de lissage d’après le [manuel NIST/SEMATECH](https://www.itl.nist.gov/div898/handbook/), sections 1.3 et 6.4.2.1.

Exécuter `python -B -m unittest test_tech_gc` à la racine pour vérifier localement le format, les séries, les corrections et plusieurs calculs. Le test ne sonde pas la disponibilité future des sites.
