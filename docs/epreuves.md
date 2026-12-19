# Sources et corrigés • version 0.2.1

La recette présente 41 fiches tirées de 25 documents DPFC. Les 36 exemples et 5 formats comprennent 19 fiches avec corrigé complet, 3 avec corrigé partiel et 18 avec barème seul. Une référence d’histoire-géographie ne dispose pas de correction spécifique. Un exemple commun à plusieurs séries a une fiche par série mentionnée. Ces chiffres ne représentent donc pas un nombre de sujets nationaux distincts.

La catégorie **Sujets de session** reste vide. Une date de session sur un sujet type, un examen blanc ou un fichier hébergé par une institution ne suffit pas à établir que l’épreuve a été administrée. Seules les séries indiquées par les documents sont attribuées. La série A n’est pas déduite des séries A1 et A2. F ne vaut pas F1, F2 ou F4. Les quatre références sans série explicite sont comptées séparément.

Les [formats d’évaluation](https://dpfc-ci.net/documents/format-devaluations/) et [modules de formation](https://dpfc-ci.net/formations-pedagogiques/modules-2/) de la DPFC sont les sources de ce lot. Les liens pointent vers les fichiers de l’éditeur. La pagination commence à la couverture et peut varier dans Word. La lecture des fichiers externes nécessite une connexion. Aucune authentification d’annales par Fomesoutra ou Mon école à la maison n’a été possible dans le réseau de préparation.

## Utilisation

Dans E041, choisir l’examen et, pour le BAC, la série. Combiner si nécessaire les filtres **Sujets de session** et **Avec corrigé complet**. Les écrans E042 à E044 permettent d’affiner la recherche. Ouvrir la fiche E045, consulter l’avertissement éventuel et copier le lien dans son navigateur. Le bouton **Consulter les références de correction** ouvre E046 avec le type de correction, les pages, les réserves et le lien du document.

Un corrigé complet couvre les parties du sujet. Cette qualification ne garantit pas l’absence de coquilles. Les divergences identifiées sont signalées sur les fiches concernées. L’ancien document Word de SVT présentant à tort les toilettes partagées comme voie de transmission du VIH a été retiré. Le format de SVT de 2025 est référencé à sa place. Le VIH ne se transmet pas par l’usage de toilettes partagées.

## Ajouter des documents sans nouvelle compilation

Le fichier de référence est [epreuves.json](../content/dpfc/epreuves.json). Pour chaque document, vérifier le pays, l’examen, la série exacte, la discipline, l’année, la session, les pages et la provenance. Comparer l’énoncé et le corrigé exercice par exercice, y compris les variantes. Consigner toute réserve dans `warning`. Conserver les droits de diffusion et les preuves de provenance dans le dossier éditorial. Ne jamais publier de copies de candidats identifiables.

Pour une annale confirmée, renseigner `kind` avec `annale`, l’année sur quatre chiffres, `session` et `evidence` avec une justification vérifiable. Dans chaque entrée de `corrections`, préciser `url`, `page`, `end`, `kind`, `note` et, pour les annales, `evidence` avec l’origine et la preuve de correspondance. Une correction proposée par un enseignant doit être identifiée comme telle. Une grille de notation seule est un `barème`. Le contrôle automatique vérifie la structure et les domaines. Il ne certifie pas l’authenticité d’un document.

Après vérification éditoriale, exécuter à la racine du projet les commandes suivantes.

```sh
python3 paper_catalog.py > content/dpfc/couverture_epreuves.csv
python3 prepare.py
python3 -m unittest -q test_papers
```

Déployer le JSON validé par remplacement atomique du fichier source sur le serveur de recette. Le bouton **Actualiser les références** récupère la liste complète via `GET /api/epreuves` sans transférer de jeton. La mise à jour reste en mémoire jusqu’au redémarrage. Les ressources intégrées suivent la prochaine compilation. Cette route publique en lecture seule est désactivée dans le lecteur pilote restreint. Aucune publication automatique ni collecte de fichiers privés n’a lieu.
