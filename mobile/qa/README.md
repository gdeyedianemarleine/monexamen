# Recette sur téléphone physique

La recette démarre l’application depuis ses sources Flutter, ouvre le laboratoire et vérifie les cinq activités. Pour chacune, elle lance puis suspend l’animation, contrôle la progression du curseur, le réinitialise, répond au quiz et attend la correction. Elle vérifie également le chargement d’au moins 303 leçons dans treize disciplines et le retour à l’accueil. Elle ne crée aucun compte, ne contacte pas le serveur métier et ne configure aucun prestataire de tests.

## Préparation

Prévoir Python 3.10+, Flutter 3.38.9, les dépendances Dart en cache, y compris celles du module Flutter `integration_test`, et un téléphone de test dédié déverrouillé en portrait. Le lanceur utilise `flutter pub get --offline`. Une compilation native peut nécessiter des téléchargements Gradle ou CocoaPods sur un poste neuf.

- Android demande le SDK et le JDK indiqués dans [ANDROID.md](../ANDROID.md), le débogage USB autorisé et un téléphone reconnu par `adb devices -l`.
- Un iPhone demande un Mac avec Xcode, CocoaPods, la confiance USB, le mode développeur et une équipe Apple autorisée à signer l’identifiant de test `ci.missionbepcbac.missionReader.qa`. Configurer la signature de développement sur le poste avant le lancement. Voir [les prérequis iOS](../ios/README.md).

## Exécution

Depuis `mobile/qa`, lancer ces commandes et remplacer l’identifiant par la valeur exacte de la première commande.

```sh
python3 run.py --list
python3 run.py --device IDENTIFIANT_FLUTTER
```

Ne pas partager les identifiants de téléphone. Le script refuse les cibles que Flutter classe comme émulateurs, simulateurs, ordinateurs ou appareils non pris en charge. Il ne choisit jamais une cible de secours. Vérifier physiquement l’appareil sur le banc de test, car la classification Flutter ne vaut pas attestation matérielle.

Une copie temporaire reçoit le module de test et un identifiant suffixé par `.qa`. L’exécution peut réinstaller l’application de test. Le script vérifie le système d’exploitation dans le processus mobile et exige le succès explicite du scénario `mission_lab_qa`. Conserver la date, le modèle, la version du système, la révision testée et le résultat dans le rapport de recette. Un échec de signature ou de connexion ne constitue pas un résultat fonctionnel.

## Vérifications sans appareil

```sh
python3 -B -m unittest -v test_selection.py
python3 run.py --check android
python3 run.py --check ios
cd ..
flutter test --no-pub --reporter expanded qa/host_test.dart
```

Les deux contrôles de plateforme analysent uniquement le code Dart du test dans une copie isolée. Le test widget rejoue le parcours à 375 × 812 points sur l’hôte. Ces vérifications ne confirment ni une compilation iOS ni une exécution physique. Même sur téléphone, un test d’intégration Flutter vérifie un binaire de développement instrumenté. Prévoir en plus l’installation du paquet signé destiné à la distribution et des essais de reprise, réseau, accessibilité et performances avant publication.
