# Côte d’Ivoire · Progressions secondaires 2026–2027

Les [publications de la DPFC](https://dpfc-ci.net/) et la [rubrique du secondaire](https://dpfc-ci.net/documents/progressions/progressions-du-secondaire-2-3-2/) ont servi à localiser les documents. Les 19 PDF du catalogue général ont été téléchargés pour l’étude. Leurs adresses exactes, empreintes SHA-256 et nombres de pages sont dans [sources.csv](sources.csv) et [sources.json](sources.json). Les PDF restent sur le site de la DPFC.

**Cette analyse éditoriale ne vaut ni agrément ni certificat de conformité.** Pour les 52 ateliers initiaux, 20 abordent directement un point repéré, 20 apportent un appui et 12 n’ont pas de correspondance explicite repérée au niveau choisi. Ces nombres classent des ateliers. Ils ne mesurent pas le pourcentage du programme traité.

## Retrouver un point dans le document

1. Rechercher l’atelier dans [alignment.csv](alignment.csv) ou [alignment.json](alignment.json). Lire le motif, la portée et les écarts.
2. Suivre les identifiants de `references` dans [progression.csv](progression.csv) ou [progression.json](progression.json). Chaque ligne regroupe des sujets apparentés sur une même page. Le champ `competency` reformule l’objectif de travail. Les éléments de `topics` résument les notions et activités. Seuls les numéros de compétence explicitement repérés sont repris. Les 157 groupes ne correspondent pas à un décompte officiel.
3. Ouvrir le lien `url`. La pagination est celle du fichier PDF, couverture comprise. Si la visionneuse ignore le fragment, saisir le numéro `page`. Par exemple, [D16-P15-04](https://dpfc-ci.net/dpfc/2027/progressions/MATHEMATIQUES%20-%20Progressions%20annuelles_DPFC_2026_2027.pdf#page=15) renvoie à la dérivabilité en terminale C, leçon 4. Le code final désigne le rang du groupe dans notre index de page.
4. Confirmer les exigences avec l’équipe pédagogique, y compris les habiletés, l’année, la série, les options, les supports et le calendrier de l’établissement. Certaines colonnes de disciplines sont menées en parallèle. L’ordre des groupes ne détermine pas les dates de cours.

| Code | Signification |
| --- | --- |
| `direct` | Au moins un contenu explicite de la page fait l’objet d’un apprentissage dans l’atelier. La séquence entière peut rester à développer. |
| `appui` | Prérequis, entraînement partiel ou transfert possible. La justification précise ce qui manque. |
| `non_repere` | Pas de correspondance explicite repérée dans les pages du niveau pour cette discipline. Les références restent vides. Les liens indiquent le périmètre examiné pour permettre une seconde lecture. |

## Périmètres publiés

Les séries sont reprises selon leur libellé. « Tle A » conserve le groupe A sans extrapoler des différences entre A1 et A2. « Tle » désigne un document sans série précisée. Une case vide de contenu ne permet pas de conclure qu’une matière est absente de l’examen.

| Discipline | Troisième | Terminale |
| --- | --- | --- |
| Mathématiques | D16 p. 5 | D16 A1 p. 13, A2 p. 14, C p. 15–16, D p. 17 |
| Physique-Chimie | D18 p. 4 | D18 C p. 10, D p. 11 |
| SVT | D19 p. 5 | D19 A p. 12, C p. 13, D p. 14 |
| Français | D12 p. 11–13 | D14 A p. 11–13, C-D p. 14–16 |
| Anglais | D02 p. 7–8 | D03 A p. 7–8, C-D p. 9–10 |
| Espagnol | D10 p. 4–5 | D10 p. 10–11 |
| Allemand | D01 p. 6–8 | D01 p. 15–17 |
| Histoire-Géographie | D15 p. 8–9 | D15 p. 14–15 |
| EDHC | D05 p. 8–9 | Aucun tableau de terminale dans D05 |
| Philosophie | Aucun tableau de troisième dans D17 | D17 A1-A2 p. 5–6, C-D-E p. 7–8 |
| Arts plastiques | D04 p. 11–13 | D04 p. 20–22 |
| Éducation musicale | D06 p. 5–6 | D06 p. 9–10 |
| EPS | D08 p. 7–11 | D09 p. 2–8 |

Les éditions pédagogiques du français ont priorité sur les doubles administratifs D11 et D13. D07 contient un répertoire musical complémentaire. Ces trois fichiers sont inventoriés sans créer de progression parallèle. D04 est un programme par habiletés. D08 et D09 donnent des **exemples** de progressions, notamment des calendriers et des fiches d’activité communs à plusieurs classes. Les sports illustrés dans ces fiches peuvent différer du calendrier proposé. D01 a été lu sur les pages numérisées. D06 mélange plusieurs niveaux sur certaines pages. Les numéros de compétences de D19 se répètent parfois et sont conservés avec le thème correspondant.

L’année 2026–2027 désigne l’édition publiée. Certaines autres classes hors périmètre portent un millésime différent, par exemple la seconde de D04 p. 14 ou les premières C-D de D14 p. 9–10. L’index des classes cibles écarte ces pages. Les progressions expérimentales de cinquième ne sont pas incluses.

## Contrôles

Les fichiers JSON servent de référence. Après relecture d’une modification, lancer depuis la racine du dépôt `python3 content/dpfc/export_csv.py`, puis `python3 -m unittest content.dpfc.test_index -v`. Pour vérifier les empreintes de téléchargements locaux, passer à `python3 content/dpfc/check_pdfs.py` le chemin du dossier où les fichiers sont nommés de `01.pdf` à `19.pdf` selon le numéro de source. Un changement de fichier nécessite une nouvelle lecture des pages concernées.
