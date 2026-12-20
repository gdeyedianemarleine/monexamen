# Relecture de la banque Android

## Relecture des 406 activités

Le lot synchronisé `4352d95ffd2dd87e5ddf1fa6abcb63480493be1f8bb34ef6488a0c003ce27eb7` contient 406 QCM supplémentaires pour les 231 activités partielles et les 175 sans correspondance du lot précédent. Les profils Flutter sont inchangés. Le registre classe les compétences et ne délivre aucun visa.

| Groupe | Direct | Partiel | Non repéré | Total |
| --- | ---: | ---: | ---: | ---: |
| Cours | 344 | 148 | 107 | 599 |
| Ateliers | 205 | 112 | 15 | 332 |
| Ensemble | 549 | 260 | 122 | 931 |

Neuf activités partielles disposent d’une correspondance directe pour leur nouvelle application. Parmi les 175 activités sans correspondance, 15 ont obtenu une correspondance directe et 38 une correspondance partielle. Une partie des références techniques provient de programmes reproduits dans les modules de formation des enseignants. La validité pour la session actuelle reste à confirmer. Voir [les référentiels techniques](referentiels-techniques.md) et [la portée des séries](perimetre-series.md).

La banque Android 0.13 reçoit les compléments sans recompilation. Les 278 cours changent de version et présentent leur nouveau QCM avant la synthèse. Le lecteur d’ateliers exige cinq blocs. Les 128 autres QCM sont accessibles dans la banque pédagogique en recherchant « Renforcement », puis en ouvrant les exercices de la fiche. Les 25 fiches associées reprennent uniquement les niveaux et séries des ateliers correspondants. Elles ne contiennent aucun fichier brut.

Le bilan de 1 408 QCM comprend les 128 questions associées par fiche. Les 763 réponses courtes sont conservées. La colonne SHA-256 du QCM dans l’onglet Renforts 406 permet de distinguer ces compléments du document de cours ou de l’atelier de base. Le registre CSV ne couvre pas séparément les fiches complémentaires. Le fichier HTML est une copie de relecture autonome. Les autorisations et les vérifications sur appareils physiques restent distinctes des tests automatisés.

## État précédent, avant les 406 compléments

Le lot `4ca7472faa3302dbeaaec5b8899bddbd64901bdadd60c76f5f6aa4eef9e05eec` contient 931 activités. Aucun visa n’est délivré par cette comparaison des progressions et guides aux contenus visibles dans Flutter.

| Groupe | Direct | Partiel | Non repéré | Total |
| --- | ---: | ---: | ---: | ---: |
| Cours | 321 | 122 | 156 | 599 |
| Ateliers | 204 | 109 | 19 | 332 |
| Ensemble | 525 | 231 | 175 | 931 |

Le lot initial 6e76dae85ebfd7c3 comptait 426 correspondances directes, 312 partielles et 193 non repérées. Parmi les 505 dernières, 87 partielles et 12 non repérées disposent maintenant d’une justification directe. Six activités supplémentaires passent de non repéré à partiel. Le classeur retrace ces changements par identifiant stable. La portée réelle des séries affichées a été vérifiée avec le filtre Flutter. Un appui ne peut devenir direct par l’ajout d’une carte que si l’énoncé et la solution correspondent au problème de transfert et que les références couvrent tous les profils concernés.

La banque conserve les 599 contenus de cours et complète leur dossier documentaire. 296 ateliers comportent des modifications pédagogiques dont 204 parmi les 505 du suivi. Les 92 autres ont bénéficié des mêmes corrections de questions et de distracteurs. Les deux activités sur l’inductance et celle sur les limites en troisième ont été remplacées, à partir des mêmes sources, par la combustion du fer, la poussée d’Archimède et le calcul littéral. Les 150 cartes de transfert accompagnent un rappel par un problème résolu. Le bilan ne vaut ni approbation de la justesse des solutions ni couverture exhaustive du programme.

### Priorités à la date du lot précédent

- Vérifier les 231 rapprochements partiels, notamment les mentions globales de terminale sans détail des séries et les activités diffusées en E en plus de C et D.
- Obtenir les référentiels de spécialité. Consulter les contrôles proposés pour les 156 cours sans correspondance dans `content/dpfc/technical_review.csv`. Les 19 ateliers sans référence suffisante comprennent 18 spécialités et une conversion binaire en troisième.
- Relire les 1 002 QCM et 763 réponses courtes. Le contrôle automatique vérifie la structure, les choix et la présence des explications.
- Conserver les décisions signées séparément du registre vierge produit pour chaque lot. Une modification du contenu exige une nouvelle décision.

## Reproduire

Depuis la racine avec Python 3.12 et Dart 3.10.8, choisir un dossier de sortie neuf. La vérification en ligne requiert PyMuPDF et l’accès aux progressions et guides officiels. Le classeur se construit séparément à partir des index du dépôt.

```sh
python -m pip install openpyxl==3.1.5 pymupdf
python -m ops.dpfc_base --online
python -m ops.dpfc_base --online --guides
python -m ops.dpfc_technical --online
python -m ops.national_review ../registre-relecture
```

Dans GitHub Actions, « Rapprochement documentaire DPFC » produit le classeur et le CSV sans modifier les autorisations. Après une synchronisation Drive publiée par le jeton automatique de GitHub Actions, lancer ce contrôle manuellement sur main. GitHub ne déclenche pas de nouveau workflow push pour ce jeton.

## Téléphones et production

Sur un téléphone de test Android équipé de la version Banque 0.13, utiliser `python ops/phone_bank.py --guide --rapport recette.json`. Le script n’installe pas l’application. Les tests unitaires du script ne constituent pas un essai sur appareil. Tester également iOS sur matériel et vérifier les signatures de distribution.

Avant une ouverture nationale, obtenir les décisions pédagogiques, le contrôle de protection des mineurs, une qualification de charge à l’échelle attendue et les signatures. Avant la vente, vérifier l’offre commerciale, l’autorisation des titres du Pass et la réponse du compte Genius Pay en lecture seule.
