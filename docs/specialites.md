# Spécialités de terminale · extension du catalogue 0.10

Dans [l’application](https://monexamen.vercel.app/app/), ouvrir **Explorer → Documents de classe → Terminale · BAC**, puis sélectionner la série. Le filtre Cours contient le cahier. Les pages 2 à 16 regroupent les fiches et les pages 17 à 31 donnent leurs corrections. Dans **Explorer → Cours**, rechercher le titre de la fiche avec le même profil pour répondre au quiz interactif.

| Série | Cahier MISSION | Fichiers d’annales et de corrections également accessibles |
|---|---|---:|
| B | Économie et gestion | 16 |
| F | Technologie et physique appliquée, appui transversal | 7 |
| F1 | Mécanique | 3 |
| F2 | Électronique | 5 |
| F3 | Électrotechnique | 3 |
| F4 | Génie civil | 3 |
| G1 | Gestion administrative | 0 |
| G2 | Comptabilité | 0 |
| GC2 | Mathématiques, appui transversal | 0 |

Les neuf cahiers regroupent 108 activités existantes et 27 nouvelles. Chaque cahier rassemble 15 fiches, 30 questions et leurs explications. Les 28 fichiers d’annales et de corrections proviennent du fonds déjà accessible dans l’application. Un même recueil peut servir plusieurs séries. Les en-têtes de sept épreuves de mathématiques attestent une portée commune F1 à F4. Les trois fichiers concernés apparaissent donc aussi sous F3 dans Documents de classe.

Les 13 autres ajouts concernent chacun une discipline générale. Les pages citées dans le catalogue se rapportent aux progressions de la DPFC 2026–2027. Le catalogue total compte désormais 204 activités de troisième et 377 de terminale. Les 149 fiches de documents de classe représentent 6 665 pages dont 202 figurent également dans le fonds antérieur. L’ensemble des deux index contient 305 identifiants de documents distincts et 9 977 pages distinctes par identifiant et numéro.

Les [sources consultées et leurs limites](sources-specialites.md) précisent les lacunes des programmes techniques. Les cahiers sont des créations MISSION. Ils ne valent ni annales officielles ni agrément de la DPFC. Les programmes spécialisés restent à rapprocher des référentiels de l’enseignement technique. Voir aussi les [contrôles préalables à la commercialisation](recette-specialites.md).

## Reproduire l’extension

Avec Python 3.12, ReportLab, PyMuPDF et les polices DejaVu Sans, conserver l’index initial de 112 fiches séparément et préparer une copie du dossier des pages. Les fichiers sources de classe ne figurent pas dans Git. La commande suivante produit les PDF, les images et le nouvel index de classe dans la copie.

```sh
python ops/workbooks.py cahiers pages --base classes-initiales.json
python extension_lessons.py
python -m unittest test_specialites test_extension_release test_materials
```

Sans l’option `--base`, le script produit les cahiers, leurs images et le manifeste cahiers.json sans remplacer classes.json. Le contrôle des fichiers d’examen utilise les identifiants du catalogue, la pagination et les mentions de série. Le circuit de publication des cours reste celui de la [version 0.10](0.10.md).
