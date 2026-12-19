# Sources et corrigés • version 0.5.0

La version 0.5.0 référence 231 fiches de session sur Fomesoutra. Le BEPC compte 64 fiches accompagnées d’un corrigé complet. Sur 167 fiches du BAC, 110 ont un corrigé complet, 9 ont des corrigés partiels et 48 restent sans correction externe. Les épreuves communes sont indexées dans plusieurs séries. Les sujets au choix sont parfois publiés séparément. Les 231 fiches renvoient à 140 URL de PDF, corrections comprises.

Le [registre des pièces manquantes](../content/dpfc/manquants.csv) détaille les 48 absences et les 9 corrections partielles. En français 2019, seul le premier sujet dispose d’un corrigé pédagogique identifié. En histoire-géographie 2023, le scan avec diagramme saute le feuillet manuscrit 2/12. En français 2023 et 2025, les trois options sont couvertes ensemble. Un corrigé complet peut donc être réparti entre plusieurs liens.

La série GC2 reste à documenter. L’[annuaire du ministère technique](https://formation-professionnelle.gouv.ci/?page_id=9227), le site de la DECO, les pages de la DPFC et les trois plans de Fomesoutra consultés n’ont pas permis d’identifier une épreuve portant cette mention. G2 et les documents de brevet de technicien en génie civil ne sont pas attribués à GC2. Les sujets régionaux de Bouaflé et de Gagnoa ont été écartés. Les fiches F, F1, F2 et F4 n’ont pas de corrigé externe associé. Deux scans de sujets incomplets (SES B 2013 et physique appliquée F2 2016) et une page de corrigé dégradée (espagnol LV1 2026) font l’objet d’un avertissement.

La recette présente également 41 fiches tirées de 25 documents DPFC. Les 36 exemples et 5 formats comprennent 19 fiches avec corrigé complet, 3 avec corrigé partiel et 18 avec barème seul. Une référence d’histoire-géographie ne dispose pas de correction spécifique. Un exemple commun à plusieurs séries a une fiche par série mentionnée. Ces chiffres ne représentent donc pas un nombre de sujets nationaux distincts.

La catégorie **Sujets de session** regroupe les épreuves identifiées sur les scans publiés par [Fomesoutra](https://www.fomesoutra.com/). Le [tableau de couverture](../content/dpfc/couverture_epreuves.csv) compte une fiche par série explicitement indiquée. Les pages et les mentions de session permettent de contrôler chaque rapprochement. L’indexation ne constitue pas une certification par le ministère. Une date de session sur un sujet type, un examen blanc ou un fichier hébergé par une institution ne suffit pas à établir que l’épreuve a été administrée. Seules les séries indiquées par les documents sont attribuées. La série A n’est pas déduite des séries A1 et A2. F ne vaut pas F1, F2 ou F4. Les quatre références sans série explicite sont comptées séparément.

Les [formats d’évaluation](https://dpfc-ci.net/documents/format-devaluations/) et [modules de formation](https://dpfc-ci.net/formations-pedagogiques/modules-2/) de la DPFC sont les sources de ce lot. Les liens pointent vers les fichiers de l’éditeur. La pagination commence à la couverture et peut varier dans Word. La lecture des fichiers externes nécessite une connexion. Mon école à la maison demande une inscription téléphonique pour accéder à l’espace visiteur. Aucun document privé n’a été collecté.

## Solutions MISSION

La banque contient une proposition originale pour chacune des 48 fiches sans correction externe et des 9 fiches avec correction partielle. Les 28 textes distincts sont reliés à 57 fiches en comparant URL, page, année, discipline et série. Les trois séries F1, F2 et F4 partagent sept épreuves de mathématiques. Les commentaires de texte, essais et dissertations admettent d’autres réponses argumentées. Les deux sujets F2 de physique appliquée restent limités par les annexes absentes et les passages illisibles. Aucun visa pédagogique ou ministériel n’est joint à ces solutions.

Dans le studio, choisir **Base pédagogique → Ressources → Type → Corrigé**. Activer **Lire** pour déplier les solutions et ouvrir les graphiques. Sélectionner la fiche pour créer une activité révisable. Une correction générée par le projet ne remplace pas un corrigé original. Le registre des sources externes à rechercher reste disponible. Les étapes de la [recherche de GC2](gc2.md) précisent les dénominations contrôlées.

Dans Flutter, choisir **Annales → BAC → Solutions MISSION**. Ouvrir un sujet puis **Lire la solution MISSION**. Les explications sont accessibles sans connexion, avec agrandissement des tracés. Le filtre **Avec corrigé complet** reste réservé aux documents externes complets. Le regroupement des fichiers se fait dans `paper_catalog.read()` à partir de [propositions.json](../content/dpfc/propositions.json). Les images sont embarquées dans `mobile/assets/figures/`. Mettre à jour les images embarquées exige une compilation.

## Utilisation

Dans E041, choisir l’examen et, pour le BAC, la série. Combiner si nécessaire les filtres **Sujets de session** et **Avec corrigé complet**. Les écrans E042 à E044 permettent d’affiner la recherche. Ouvrir la fiche E045, consulter l’avertissement éventuel et utiliser **Ouvrir le document source** sur le Web ou copier le lien dans son navigateur. Le bouton **Consulter les références de correction** ouvre E046 avec le type de correction, les pages, les réserves et le lien du document.

Un corrigé complet couvre les parties du sujet. Cette qualification ne garantit pas l’absence de coquilles. Les divergences identifiées sont signalées sur les fiches concernées. L’ancien document Word de SVT présentant à tort les toilettes partagées comme voie de transmission du VIH a été retiré. Le format de SVT de 2025 est référencé à sa place. Le VIH ne se transmet pas par l’usage de toilettes partagées.

## Ajouter des documents sans nouvelle compilation

Le fichier de référence est [epreuves.json](../content/dpfc/epreuves.json). Pour chaque document, vérifier le pays, l’examen, la série exacte, la discipline, l’année, la session, les pages et la provenance. Comparer l’énoncé et le corrigé exercice par exercice, y compris les variantes. Consigner toute réserve dans `warning`. Conserver les droits de diffusion et les preuves de provenance dans le dossier éditorial. Ne jamais publier de copies de candidats identifiables.

Pour une annale confirmée, renseigner `kind` avec `annale`, l’année sur quatre chiffres, `session` et `evidence` avec une justification vérifiable. Dans chaque entrée de `corrections`, préciser `url`, `page`, `end`, `kind`, `note` et, pour les annales, `evidence` avec l’origine et la preuve de correspondance. Une correction proposée par un enseignant doit être identifiée comme telle. Une grille de notation seule est un `barème`. Le contrôle automatique vérifie la structure et les domaines. Il ne certifie pas l’authenticité d’un document.

Après vérification éditoriale, exécuter à la racine du projet les commandes suivantes.

```sh
python3 paper_catalog.py > content/dpfc/couverture_epreuves.csv
python3 paper_catalog.py --missing > content/dpfc/manquants.csv
python3 prepare.py
python3 -m unittest -q test_papers
```

Déployer le JSON validé par remplacement atomique du fichier source sur le serveur de recette. Le bouton **Actualiser les références** récupère la liste complète via `GET /api/epreuves` sans transférer de jeton. La mise à jour reste en mémoire jusqu’au redémarrage. Les ressources intégrées suivent la prochaine compilation. Cette route publique en lecture seule est désactivée dans le lecteur pilote restreint. Aucune publication automatique ni collecte de fichiers privés n’a lieu.
