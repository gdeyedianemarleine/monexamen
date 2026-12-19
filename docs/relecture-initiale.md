# Relecture du lot initial de 52 activités

## Périmètre et méthode

La relecture porte sur les 52 titres de [content/lessons.json](../content/lessons.json), après enrichissement en mémoire par [prepare.bundle()](../prepare.py). Dans la version examinée, ce lot compte quatre activités par discipline, pour treize disciplines. Il fait partie des 303 activités assemblées. Le présent compte rendu ne porte pas sur les 251 autres activités.

Le contrôle a retrouvé les 52 titres dans le même ordre et vérifié leur structure avec le validateur du serveur. Les questions, réponses attendues et justifications ont été relues à partir des blocs assemblés, notamment après insertion des choix de réponse. Les constats ci-dessous décrivent l’état au moment de la relecture, avant toute correction éditoriale ultérieure.

| Éléments du lot initial | Nombre | Résultat |
| --- | ---: | --- |
| QCM d’origine | 52 | Trois options distinctes et indice valide pour chacun |
| QCM supplémentaires du cahier | 26 | Réponse et justification présentes pour chacun |
| Questions à compléter | 52 | Réponse attendue et justification présentes |
| Cartes mémoire | 52 | Recto et réponse disponibles |
| Laboratoires intégrés | 5 | Lentilles, réseau alimentaire, circuit, projectile et dérivée |

## Corrections prioritaires signalées

Les deux clés de réponse suivantes désignent la bonne proposition, mais le commentaire désigne une autre position. Le constructeur insère la bonne réponse à une position variable. Il faut donc reprendre le sens du choix dans l’explication.

| Leçon et référence examinée | Décalage observé | Formulation proposée |
| --- | --- | --- |
| Dissertation et concession, [français, ligne 60](../content/04-francais.txt#L60) | « La première progression » désigne un plan chronologique. La bonne proposition est la deuxième. | « Examiner la morale explicite puis d’autres formes d’utilité permet de discuter la nécessité d’une leçon morale. » |
| Construire une problématique, [philosophie, ligne 44](../content/10-philo.txt#L44) | « La première phrase » désigne un constat historique. La réponse interrogative correcte est la troisième. | « La question oppose la nécessité d’examiner les idées au risque de ne jamais conclure. » |

Dans [Reporting an interview, ligne 60](../content/05-anglais.txt#L60), la mention de la première réponse concorde avec l’ordre observé. Une réorganisation future pourrait la rendre fausse. On peut écrire « La formulation conserve Aya comme sujet et situe sa fatigue le lundi. »

## Calculs et simulations

Un contrôle Python ponctuel a recalculé 34 réponses numériques et comparé les résultats aux réponses effectivement désignées après assemblage. Il a porté sur 21 questions à compléter, 5 QCM initiaux et 8 QCM supplémentaires. Les 34 valeurs concordent. Les grandeurs et unités ont été relues séparément. Quelques repères permettent de vérifier les calculs.

| Activité | Calcul de contrôle |
| --- | --- |
| Pythagore et diagonales | √(8² + 15²) = 17 m |
| Dérivée et tangente | Pour 2x² + 5x, f′(2) = 4 × 2 + 5 = 13. Pour x³ − 4x, f′(2) = 8. |
| Suites géométriques et croissance | 80 × 1,25² = 125 |
| Loi d’Ohm et puissance | 8²/16 = 4 W et 6/20 = 0,3 A |
| Concentration et dosage acido-basique | 0,20 × 0,250 = 0,050 mol pour la question supplémentaire |
| Densité et contrastes territoriaux | 75 000/500 = 150 habitants/km² |
| Tempo et durée d’une phrase | 24 × 60/120 = 12 s |
| Analyser une stratégie de jeu | 15/20 × 100 = 75 % |

**Paramètres à distinguer.** Dans « Projectile et énergie mécanique », le calcul écrit utilise une balle de 0,2 kg avec g = 10 m/s² et des composantes initiales de 6 et 10 m/s. Son énergie initiale vaut 0,2 × (6² + 10²)/2 = 13,6 J et sa vitesse au sommet vaut 6 m/s. Les laboratoires [Web](../web/lab.js) et [Flutter](../mobile/lib/lab.dart) emploient une masse de 1 kg et g = 9,81 m/s². Les deux modèles sont cohérents séparément. Présenter le laboratoire comme une seconde expérience et rappeler les paramètres dans la question sur le premier lancer évitera d’assimiler les deux jeux de résultats.

Dans « Dérivée et tangente », l’exercice écrit introduit une parabole et la simulation utilise une famille cubique. Le contrôle porte sur le signe de la pente. L’élève doit identifier la nouvelle fonction avant de comparer les valeurs.

## Réserves pédagogiques

- Le catalogue consulté classe 20 activités en correspondance directe, 20 en appui et 12 sans repère explicite dans la progression retenue. Le statut de chacune est documenté dans [alignment.csv](../content/dpfc/alignment.csv). Les activités sans repère incluent notamment « Réseaux alimentaires » et « Lire une courbe de photosynthèse ».
- Les questions qui renvoient à une situation précédente supposent l’accès à cet énoncé. C’est le cas du gain de dioxygène pour 200 mL de sang et de l’analyse des deux documents sur le marché. Pour les réutiliser dans une épreuve autonome, joindre les données de départ.
- L’exercice espagnol « Expresar un deseo » présente deux fois la même phrase à compléter avec « vengas », dans le QCM initial puis dans le complément. Les deux réponses sont correctes mais les deux points de contrôle portent sur le même item. Une variante avec un autre sujet grammatical améliorerait la mesure de l’acquisition.
- Cette revue de cohérence n’établit pas l’homologation des activités. Une relecture par discipline reste nécessaire avant diffusion scolaire, notamment pour l’interprétation des textes et la pertinence des distracteurs.

Aucune source pédagogique ni aucun export n’a été modifié durant cette relecture.

## Suivi des corrections

Dans la version 0.2.0, les trois explications de français, philosophie et anglais citées plus haut s’appuient désormais sur le contenu de la réponse. L’exercice du projectile distingue le calcul sur papier de la simulation et précise la masse et la pesanteur du simulateur. La répétition en espagnol reste un point de révision éditoriale. Ce suivi interne ne vaut pas visa pédagogique.
