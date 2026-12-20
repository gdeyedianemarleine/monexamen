# MISSION Intégrale pour Android

L’édition Flutter de test porte l’identifiant `ci.missionbepcbac.compacte`. Elle apparaît sous le nom MISSION Révisions et peut coexister avec l’ancienne Intégrale. Les données de l’autre application ne sont pas transférées. Elle ne demande aucune permission Internet. Le fichier d’installation pèse environ 267 Mo. Prévoir de l’espace supplémentaire pour l’installation, car Android extrait les bibliothèques natives. Une nouvelle signature de test peut empêcher l’installation par-dessus une version antérieure. Sauvegarder son travail avant toute désinstallation.

## Repères pour essayer l’application

Depuis **Accueil → Documents**, rechercher un titre et ouvrir les pages sans réseau. La conversion WebP privilégie les contours du texte. Les scans illustrés sont réduits à 1 040 pixels de côté au maximum, les autres à 1 400. Les couleurs et les traits fins peuvent changer. Conserver les originaux pour les documents de référence.

Dans un cours, toucher le signet pour autoriser la mémorisation locale. **Reprendre** ramène à la dernière étape avec les corrections déjà obtenues. Les essais sont mémorisés comme justes ou faux, sans texte libre des réponses. Le bouton de notes est alors disponible. En fin de leçon, reprendre les questions manquées puis enregistrer le résultat. Les préférences du profil permettent d’effacer les données locales.

Dans **Profil → Tous les espaces**, saisir un code complet comme **E026**. Les 150 entrées ont un libellé et une destination vérifiés par le test de navigation.

| Accès | Contenu |
|---|---|
| E007 et E008 | Choisir le BEPC ou le BAC puis la série. Les filtres déterminent les leçons visibles parmi les 599 activités. |
| E024 | Explorer trois capsules dessinées et calculées sur l’appareil. Mettre en pause et avancer par étapes. |
| E026 | Rechercher les 338 documents par titre. Le lecteur ouvre les pages à la demande et permet le zoom. |
| E041 à E046 | Filtrer le catalogue des épreuves et consulter les corrigés disponibles. Le nombre de références diffère du nombre de fichiers, car certains sont communs à plusieurs séries. |
| E086, E087 et onglet Labo 3D | Essayer les cinq simulations et les scènes du tir, du pendule et de l’orbite. L’assistant local utilise des paramètres définis dans le code. |
| E094 et onglet Jeux | Répondre aux questions de Cap sur Orion ou associer des cartes dans Les duos. |
| E101 à E110 | Consulter volontairement les résultats du parcours en famille. Aucun compte parent distant. |
| E111 à E120 | Préparer un brouillon, le tester, vérifier la source et copier le JSON. |
| E121 à E130 | Préparer une séance et répartir des groupes sans liste nominative. |
| E131 à E150 | Examiner les ressources embarquées, les activités et le stockage local. |

Les fonctions qui exigent une connexion ont été adaptées à un usage local. Aucune transaction, publication sur le serveur, gestion d’autres utilisateurs ou synchronisation multisupport. Les résultats et certains brouillons persistent sur le téléphone. La lecture vocale native dépend des voix françaises installées. Le rapprochement avec les programmes ne constitue pas un visa pédagogique. Les tests automatisés ne remplacent pas des essais en mode avion sur des appareils physiques.

## Produire le paquet

Le workflow [MISSION Intégrale hors ligne](../.github/workflows/integrale.yml) se lance depuis Actions sur main. Utiliser uniquement le fichier final `MISSION-Integrale.apk` accompagné de son empreinte. Le premier APK construit par Gradle est intermédiaire et ne contient pas encore les images.

1. `python3 ops/offline_lessons.py` régénère le catalogue à partir des trois registres. Une divergence bloque la compilation.
2. `python3 ops/offline_scans.py fetch scans` récupère uniquement les pages et les deux index publics listés dans `offline/pages.json`. Les empreintes de chaque fichier sont vérifiées, y compris pour les fichiers provenant du cache.
3. Depuis la racine, installer les dépendances dans un environnement Python isolé avec `python3 -m pip install Pillow==12.2.0 numpy==2.3.5`, puis exécuter `python3 ops/compact_pages.py scans compact`. Dans mobile, exécuter `flutter pub get --enforce-lockfile`, puis `MISSION_ANDROID_MODE=offline flutter build apk --release --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_COMPACT=true`.
4. Toujours dans mobile, exécuter `flutter test --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_TEST_SCANS="$(realpath ../scans)" test/*offline*test.dart`.
5. Depuis la racine, exécuter `bash ops/offline_apk.sh compact dist`. Le script ajoute les pages, aligne les bibliothèques natives, signe avec le certificat Android de test et contrôle l’APK complet. Vérifier le téléchargement avec `sha256sum -c MISSION-Integrale.apk.sha256` dans son répertoire.

Une actualisation des documents nécessite une nouvelle version de l’APK. Régénérer l’inventaire depuis le dossier des pages contrôlées avec `python3 ops/offline_scans.py index DOSSIER`, mettre à jour les catalogues, puis rejouer les tests avant diffusion.

## Contrôles de distribution

Le seuil de publication est strictement inférieur à 300 673 957 octets pour une base de 1 503 369 783 octets. Le workflow complémentaire installe l’artefact sur un émulateur Android 15 en mode avion, choisit le BEPC, relance le processus et vérifie deux pages. Consulter séparément le résultat du contrôle après la préversion GitHub.

La préversion utilise une signature temporaire. Pour une signature de distribution, réserver un poste de signature sécurisé et fournir uniquement à l’étape finale `ops/offline_apk.sh` les variables `MISSION_OFFLINE_SIGNING=distribution`, `MISSION_KEYSTORE`, `MISSION_KEY_ALIAS`, `MISSION_STORE_PASSWORD`, `MISSION_KEY_PASSWORD` et `MISSION_CERT_SHA256` (empreinte de certificat de référence). Utiliser un répertoire de sortie vierge. Le script contrôle l’empreinte après signature et refuse un certificat Android Debug dans ce mode. Ne pas publier le fichier intermédiaire. Prévoir un numéro de version croissant, des essais de mise à jour avec la même clé sur appareils réels, une revue des contenus et un contrôle de confidentialité avant diffusion.
