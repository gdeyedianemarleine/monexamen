# Contrôles mobiles avant distribution

Les commandes partent de la racine du dépôt. Utiliser Python 3.10 ou plus et Flutter 3.38.9. Les essais instrumentés et la validation des paquets de distribution portent sur deux binaires différents. Aucun script ci-dessous ne loue de téléphone ni ne soumet une application à une boutique.

## Essais sur téléphones

Préparer les [dépendances de la recette](../mobile/qa/README.md). Utiliser un appareil dédié, déverrouillé en portrait, raccordé à la machine de test. La cible instrumentée utilise un identifiant distinct en `.qa` et peut remplacer une installation de test antérieure. Le scénario local contrôle les cinq animations, leurs quiz et le chargement des contenus dans les treize matières. Il ne valide ni les paiements ni le service distant.

```sh
python3 -B ops/device_matrix.py inventory
```

L’inventaire compte les appareils compatibles sans afficher leurs identifiants. Renseigner localement `MISSION_ANDROID_DEVICE` ou `MISSION_IOS_DEVICE` avec l’identifiant Flutter exact du téléphone autorisé, consultable avec `flutter devices`. Ne pas le publier. Lancer une des commandes suivantes avec un nouveau chemin de rapport hors dépôt.

```sh
python3 -B ops/device_matrix.py android --report /tmp/mission-android.json
python3 -B ops/device_matrix.py ios --report /tmp/mission-ios.json
python3 -B ops/device_matrix.py both --report /tmp/mission-ensemble.json
```

Le lanceur exige la cible indiquée avant et après l’essai. Il refuse les émulateurs et les simulateurs identifiés par Flutter, contrôle ADB sur Android et vérifie l’inscription de l’iPhone au profil de développement. Sur Mac, installer le certificat Apple Development avec sa clé privée dans le trousseau et le profil iOS dans Xcode. Fournir les quatre variables du tableau ci-dessous avec le préfixe `MISSION_IOS_QA_` au lieu de `MISSION_IOS_`. L’identifiant doit se terminer par `.qa`. Le profil doit autoriser le débogage et contenir l’UDID du téléphone.

Un rapport contient la date UTC, l’empreinte des sources Dart et ressources, le scénario et le résultat par système. Le statut `passed` demande un événement de succès explicite, sans test ignoré. Tout statut `not_validated` fait échouer la commande. Le rapport ne contient aucun numéro de série. Vérifier physiquement la cible et consigner le modèle, la version du système et la révision dans le dossier de recette privé. Le classement logiciel ne constitue pas une attestation matérielle.

## Distribution iOS

Utiliser un Mac privé équipé de Xcode 16 ou ultérieur, CocoaPods et une identité Apple Distribution déjà valide dans le trousseau avec sa clé privée. Le profil App Store doit déjà être installé. Le script travaille dans une copie temporaire et ne demande aucune mise à jour des profils. Aucun mot de passe, profil, fichier P12 ou certificat privé ne doit entrer dans le dépôt.

| Variable | Valeur |
| --- | --- |
| `MISSION_IOS_TEAM` | Identifiant Apple de l’équipe autorisée |
| `MISSION_IOS_BUNDLE_ID` | Identifiant exact de l’application enregistrée |
| `MISSION_IOS_PROFILE` | Chemin absolu hors dépôt du profil App Store installé |
| `MISSION_IOS_CERT_SHA256` | Empreinte SHA-256 du certificat Apple Distribution, avec ou sans deux-points |
| `MISSION_API` | URL publique HTTPS se terminant par `/api/lessons`, requise uniquement pour la distribution |

```sh
python3 -B mobile/ios/distribute.py check
python3 -B mobile/ios/distribute.py export
```

Le contrôle exige un profil iOS non expiré, une identité correspondante et une réponse JSON publique sur HTTPS. L’export active `MISSION_LIVE=true`, crée une archive Xcode et exporte localement une IPA App Store. Il vérifie la signature, l’empreinte du certificat, l’identifiant et les ressources avant d’écrire `mobile/build/ios/MISSION.ipa` et sa somme SHA-256. Un fichier déjà présent bloque la commande. Une IPA App Store ne s’installe pas directement sur un iPhone. La validation par TestFlight et la soumission sont des opérations séparées. Vérifier les icônes et les déclarations de confidentialité avant toute soumission.

## Android et essais complémentaires

Suivre [la procédure Android](../mobile/ANDROID.md) pour distinguer l’APK de recette connectée de la signature de distribution. Exécuter les essais sans secrets de production dans l’environnement. Pour chaque paquet candidat, conserver son empreinte et vérifier sur téléphone le lancement à froid, la reprise après mise en veille, le changement de réseau, la lecture hors ligne, l’agrandissement du texte, le lecteur d’écran et la réduction des animations. Documenter les anomalies sans enregistrer d’identifiants personnels.

## Contrôles sans téléphone

```sh
python3 -B ops/test_device_matrix.py
python3 -B mobile/ios/verify_ios.py
python3 -B mobile/qa/run.py --check android
python3 -B mobile/qa/run.py --check ios
(cd mobile && flutter test --no-pub qa/host_test.dart)
```

Ces vérifications couvrent les profils synthétiques, les événements du lanceur, la structure Xcode et le parcours Flutter sur l’hôte. Elles ne signent aucun binaire et ne valident pas une installation physique.
