# MISSION Ateliers sur Android

L’édition Flutter de test porte l’identifiant `ci.missionbepcbac.ateliers`. Elle peut coexister avec MISSION Révisions, sans transfert automatique des données. Les cours et les quiz fonctionnent en mode avion. La permission Internet permet à l’élève de récupérer le catalogue publié en touchant **Actualiser les ateliers**. Aucun compte Drive n’est demandé.

## Parcours élève

Choisir **BEPC** pour la Troisième ou **BAC** avec la série de Terminale. Ouvrir **Ateliers**, puis choisir une matière ou chercher une notion. Le bouton **Quiz express** utilise les premières activités de la sélection. Un défi associe une explication, une carte à retourner, un QCM corrigé, une réponse courte et une synthèse. Les cours guidés, exercices, devoirs et jeux utilisent le même catalogue filtré.

Dans un cours, toucher le signet pour autoriser la mémorisation locale. **Reprendre** ramène à la dernière étape avec les corrections déjà obtenues. Les essais sont mémorisés comme justes ou faux, sans texte libre des réponses. Le bouton de notes est alors disponible. En fin de leçon, reprendre les questions manquées puis enregistrer le résultat. Les préférences du profil permettent d’effacer les données locales.

Dans **Profil → Tous les espaces**, saisir un code complet comme **E026**. Les 150 entrées ont un libellé et une destination vérifiés par le test de navigation.

| Accès | Contenu |
|---|---|
| E007 et E008 | Choisir le BEPC ou le BAC puis la série. Les filtres déterminent les leçons visibles parmi les 599 activités initiales et les ateliers publiés. |
| E024 | Explorer trois capsules dessinées et calculées sur l’appareil. Mettre en pause et avancer par étapes. |
| E026 | Filtrer les activités de son parcours, ouvrir une notion et retourner une carte avant de répondre aux questions. |
| E041 à E046 | Filtrer le catalogue des épreuves et consulter les corrigés disponibles. Le nombre de références diffère du nombre de fichiers, car certains sont communs à plusieurs séries. |
| E086, E087 et onglet Labo 3D | Essayer les cinq simulations et les scènes du tir, du pendule et de l’orbite. L’assistant local utilise des paramètres définis dans le code. |
| E094 et onglet Jeux | Répondre aux questions de Cap sur Orion ou associer des cartes dans Les duos. |
| E101 à E110 | Consulter volontairement les résultats du parcours en famille. Aucun compte parent distant. |
| E111 à E120 | Préparer un brouillon, le tester, vérifier la source et copier le JSON. |
| E121 à E130 | Préparer une séance et répartir des groupes sans liste nominative. |
| E131 à E150 | Examiner les ressources embarquées, les activités et le stockage local. |

Les fonctions qui exigent une connexion ont été adaptées à un usage local. Aucune transaction, publication sur le serveur, gestion d’autres utilisateurs ou synchronisation multisupport. Les résultats et certains brouillons persistent sur le téléphone. La lecture vocale native dépend des voix françaises installées. Le rapprochement avec les programmes ne constitue pas un visa pédagogique. Les tests automatisés ne remplacent pas des essais en mode avion sur des appareils physiques.

## Transformer les supports Drive

La dernière collecte a recensé 133 entrées. Le registre de 113 sources retenues regroupe 43 supports de Troisième et 70 de Terminale. Les versions redondantes, les ressources hors périmètre, l’archive et un fichier vide ne donnent pas lieu à une activité indépendante. Une source peut contribuer à plusieurs notions, et plusieurs manuels peuvent partager un atelier. Les 61 ateliers correspondent à une sélection de notions et de problèmes, sans transcription intégrale des ouvrages.

1. Sur un poste de préparation privé, définir `MISSION_DRIVE_FOLDER` avec l’identifiant du dossier pédagogique partagé. Lancer `python ops/refresh_workshops.py "$HOME/.mission-studio/drive"`. Cette commande peut être planifiée hors de l’application. L’option `--local` réutilise la collecte existante.
2. Examiner le registre `offline/drive_sources.json`. Vérifier le niveau dans le contenu, indépendamment du nom du dossier. Les changements d’empreinte des sources répertoriées bloquent le remplacement. Pour les gros fichiers et les OCR, déposer les transcriptions contrôlées dans `curated/<sha256>.txt` dans la boîte privée. Le registre accepte aussi les anciennes transcriptions vérifiées par leur empreinte. Ne publier ni la boîte ni les transcriptions.
3. Les règles de `content/workshops.txt` et `content/workshop_other.txt` associent les notions reconnues à des séquences pédagogiques rédigées. `ops/workshop_cases.py` extrait certaines données numériques et recalcule les solutions. Les notions sans règle appellent une intervention éditoriale. Vérifier les rapprochements et les exclusions dans `review.json`, puis relire les activités produites.
4. Après relecture, copier uniquement le fichier généré `workshops.json` vers `mobile/assets/workshops.json`, exécuter les tests et publier sur la branche main. L’application lit le JSON public depuis GitHub, sans identifiant élève ni clé. Une erreur réseau ou de format laisse le dernier catalogue valide disponible. Le cache du serveur peut retarder la disponibilité de quelques minutes.

## Produire le paquet

Le workflow [MISSION Intégrale hors ligne](../.github/workflows/integrale.yml) se lance depuis Actions sur main. L’artefact final est `MISSION-Integrale.apk`. Vérifier le téléchargement avec `sha256sum -c MISSION-Integrale.apk.sha256` dans son répertoire.

1. À la racine, exécuter `python3 ops/offline_lessons.py` et `python3 -m unittest test_workshops test_integrale`.
2. Dans mobile, exécuter `flutter pub get --enforce-lockfile`, puis `flutter test --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_WORKSHOP_SYNC=true test/*offline*test.dart`.
3. Compiler avec `MISSION_ANDROID_MODE=offline flutter build apk --release --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_WORKSHOP_SYNC=true`.
4. Depuis la racine, exécuter `bash ops/offline_apk.sh dist`. Le script contrôle les ressources, les architectures natives, la signature, l’absence de scans, PDF et Word, et la limite de 50 Mo.

Pour essayer une branche sans publier de préversion, lancer [APK Android](../.github/workflows/android.yml) en mode **offline**, puis [Installation Android hors ligne](../.github/workflows/compact-device.yml) avec le numéro de cette exécution.

## Contrôles de distribution

Le workflow complémentaire installe l’artefact sur un émulateur Android 15 en mode avion, choisit le BEPC, relance le processus, ouvre un atelier et vérifie une carte et une correction. Consulter son résultat après publication de la préversion.

La préversion utilise une signature temporaire. Pour une signature de distribution, réserver un poste de signature sécurisé et fournir uniquement à l’étape finale `ops/offline_apk.sh` les variables `MISSION_OFFLINE_SIGNING=distribution`, `MISSION_KEYSTORE`, `MISSION_KEY_ALIAS`, `MISSION_STORE_PASSWORD`, `MISSION_KEY_PASSWORD` et `MISSION_CERT_SHA256` (empreinte de certificat de référence). Utiliser un répertoire de sortie vierge. Le script contrôle l’empreinte après signature et refuse un certificat Android Debug dans ce mode. Ne pas publier le fichier intermédiaire. Prévoir un numéro de version croissant, des essais de mise à jour avec la même clé sur appareils réels, une revue des contenus et un contrôle de confidentialité avant diffusion.
