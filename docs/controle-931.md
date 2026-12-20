# Relecture de la banque Android

Le lot `6e76dae85ebfd7c346ee36a77a17f588a10b863865fafffca2a22a5ee09cb170` contient 931 activités. Ce relevé ne décerne aucun visa. Il compare les rubriques des progressions et guides aux activités visibles par profil dans Flutter.

| Groupe | Direct | Partiel | Non repéré | Total |
| --- | ---: | ---: | ---: | ---: |
| Cours | 307 | 132 | 160 | 599 |
| Ateliers | 119 | 180 | 33 | 332 |
| Ensemble | 426 | 312 | 193 | 931 |

Le contrôle par profil fait passer 72 cours du statut direct au statut partiel. Pour 58 cours, aucune série explicite ne couvre tous les profils affichés. Pour 14 autres, la mention A seule ne permet pas de conclure pour A1 et A2. Les rattachements reposent sur les index éditoriaux et sur les familles de titres des ateliers. Une notion repérée ne garantit ni la justesse des solutions ni la couverture complète du programme.

## Priorités de relecture

- Filtrer les ateliers de troisième sur « Non repéré ». Vérifier en priorité les deux exercices sur l’inductance de bobines et celui sur la limite de 3 + 1/x. Les références identifiées concernent la terminale.
- Obtenir les programmes correspondant aux séries techniques et à l’informatique. Un annuaire de séries ne suffit pas pour valider une compétence.
- Relire les énoncés et les corrigés. Les contrôles automatiques couvrent les choix, les indices de réponse et la présence des explications pour 1 002 QCM et 763 réponses courtes.
- Rattacher chaque décision à l’empreinte du contenu. Le registre produit contient uniquement des lignes A_RELIRE. Le conserver séparément des décisions signées. Les identifiants locaux et serveur peuvent différer.

## Reproduire

Depuis la racine avec Python 3.12 et Dart 3.10.8, choisir un dossier de sortie neuf. La vérification en ligne requiert PyMuPDF et l’accès aux 19 PDF officiels. Le classeur se construit séparément à partir des index du dépôt.

```sh
python -m pip install openpyxl==3.1.5 pymupdf
python -m ops.dpfc_base --online
python -m ops.national_review ../registre-relecture
```

Dans GitHub Actions, « Rapprochement documentaire DPFC » produit le classeur et le CSV sans modifier les autorisations. Après une synchronisation Drive publiée par le jeton automatique de GitHub Actions, lancer ce contrôle manuellement sur main. GitHub ne déclenche pas de nouveau workflow push pour ce jeton.

## Téléphones et production

Sur un téléphone de test Android équipé de la version Banque 0.13, utiliser `python ops/phone_bank.py --guide --rapport recette.json`. Le script n’installe pas l’application. Les tests unitaires du script ne constituent pas un essai sur appareil. Tester également iOS sur matériel et vérifier les signatures de distribution.

Avant une ouverture nationale, obtenir les décisions pédagogiques, le contrôle de protection des mineurs, une qualification de charge à l’échelle attendue et les signatures. Avant la vente, vérifier l’offre commerciale, l’autorisation des titres du Pass et la réponse du compte Genius Pay en lecture seule.
