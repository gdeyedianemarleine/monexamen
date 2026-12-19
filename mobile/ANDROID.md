# Android · Démonstration et distribution

Le module utilise `ci.missionbepcbac.mission_reader`. Une compilation Flutter `--release` seule crée un APK **de test**. Seul le parcours de distribution ci-dessous active la signature de production. Les trois modes partagent le même identifiant et Android refuse les mises à jour entre signatures différentes.

## Utiliser la version locale

Le catalogue embarqué et les interactions locales sont accessibles sur l’appareil. La synchronisation et les comptes serveur ont besoin de l’API Python. Par défaut, l’application contacte le port 8765 de l’appareil. Pour tester avec le serveur lancé sur le poste de développement et un appareil Android de test déjà autorisé, exécuter ces commandes depuis le dossier mobile.

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb reverse tcp:8765 tcp:8765
adb shell am start -n ci.missionbepcbac.mission_reader/.MainActivity
```

Si le paquet existant porte une autre signature, Android refuse la mise à jour. Conserver les données avant toute suppression éventuelle. Le transfert de port disparaît au débranchement. Pour le retirer manuellement, utiliser `adb reverse --remove tcp:8765`.

## Recompiler pour un test

Une machine de compilation a besoin de Flutter 3.38.9, d’un JDK 21, du SDK Android 36, des Build Tools 35.0.0 et 36.0.0, du NDK 27.3.13750724 et de CMake 3.22.1. Préparer les outils dans une installation dont les licences concernées sont déjà configurées. Flutter régénère les lanceurs Gradle et les fichiers locaux nécessaires. Les sources n’incluent aucune configuration spécifique au poste.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --no-pub
```

Pour cibler un serveur distant accessible sur HTTPS, ajouter `--dart-define=MISSION_API=https://votre-domaine.example/api/lessons` à la dernière commande avec l’adresse réelle de votre instance. L’API locale peut rester accessible en HTTP sur l’adresse de boucle locale. Ne pas intégrer de clé privée à cette URL.

## Vérifier l’artefact

```sh
apk=build/app/outputs/flutter-apk/app-release.apk
tools="$ANDROID_HOME/build-tools/36.0.0"
"$tools/apksigner" verify --verbose "$apk"
"$tools/aapt" dump badging "$apk"
"$tools/zipalign" -c -P 16 -v 4 "$apk"
python3 android/verify_apk.py "$apk"
```

Le workflow `.github/workflows/android.yml` prépare un APK de test sur GitHub Actions. La signature générée sur un autre poste ou lors d’une autre exécution peut être différente.


## Recette connectée avec signature de test

Depuis `mobile/`, après la préparation des dépendances, utiliser cette commande pour tester les comptes et les annales sur le service réel. Ce mode exige exactement cette URL et bloque le trafic en clair. Le mode Android ne permet aucun achat. Les actions de compte et les sauvegardes peuvent modifier les données du serveur. Utiliser un compte de test et éviter les données personnelles.

```sh
MISSION_ANDROID_MODE=recette flutter build apk --release --no-pub \
  --dart-define=MISSION_LIVE=true \
  --dart-define=MISSION_API=https://monexamen.vercel.app/api/lessons
cp build/app/outputs/flutter-apk/app-release.apk build/MISSION-0.6-connectee.apk
```

Le mode `recette` est le seul qui accepte `MISSION_LIVE=true` avec une signature de test. Il refuse les secrets de distribution et les simulations de paiement. Conserver séparément l’APK hors ligne avant de compiler, car Flutter réutilise le même fichier de sortie. Sur un appareil, cette installation remplace la version hors ligne si les signatures correspondent. Pour isoler les données de ces deux tests, utiliser des profils Android distincts.

## Préparer une distribution signée

Exécuter les commandes depuis `mobile/` dans un environnement de compilation privé, avec Python 3.10 ou plus et `ANDROID_HOME` défini. Utiliser un répertoire de travail distinct de celui des tests. Flutter réutilise les mêmes chemins de sortie. Préparer les dépendances, analyser et tester avant de charger les secrets.

Injecter les variables suivantes via le gestionnaire de secrets de la machine ou du service de compilation. Ne jamais les enregistrer dans le dépôt. Seule l’URL est publique et intégrée à l’application.

| Variable | Valeur attendue |
| --- | --- |
| `MISSION_API` | URL HTTPS publique exacte du catalogue, terminée par `/api/lessons` |
| `MISSION_KEYSTORE` | Chemin absolu du magasin de clés JKS ou PKCS12 conservé hors du dépôt |
| `MISSION_STORE_PASSWORD` | Mot de passe du magasin |
| `MISSION_KEY_ALIAS` | Alias de la clé de distribution ou d’importation Play |
| `MISSION_KEY_PASSWORD` | Mot de passe de cette clé |
| `MISSION_CERT_SHA256` | Empreinte SHA-256 attendue du certificat de cette clé, 64 chiffres hexadécimaux avec ou sans séparateurs deux-points |

Pour vérifier l’empreinte, consulter le registre de certificats de l’équipe et comparer avec la sortie de `keytool -list -v -keystore "$MISSION_KEYSTORE" -alias "$MISSION_KEY_ALIAS"`. Saisir le mot de passe à l’invite. Pour un bundle Play, utiliser le certificat de la clé d’importation.

```sh
python3 android/production.py check
python3 android/production.py apk
python3 android/production.py appbundle
```

La commande `check` contrôle la présence des variables, le fichier et le catalogue public. Elle envoie un GET anonyme sans redirection et exige une réponse JSON HTTP 200 contenant une liste `lessons`, sans rôle authentifié. La connectivité HTTPS du serveur est nécessaire au moment de la compilation. L’URL ne peut contenir ni identifiant, ni paramètre, ni fragment.

Choisir `apk` pour l’installation directe ou `appbundle` pour préparer un fichier AAB. Le lanceur définit `MISSION_ANDROID_MODE=production`, transmet les paramètres Dart `MISSION_API` et `MISSION_LIVE=true`, puis Gradle répète la sonde réseau, contrôle la validité et l’empreinte du certificat, et interdit la signature Android Debug. La configuration réseau de production refuse le trafic en clair, même sur la boucle locale. Aucun mot de passe n’est transmis dans les arguments de commande ou dans les paramètres Dart.

Après réussite, récupérer le fichier voulu et sa somme SHA-256 adjacente.

- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

En cas d’échec, ne pas distribuer un fichier resté dans ces répertoires. Le script vérifie la signature et son empreinte, puis, pour un APK, l’alignement et les ressources. Il ne publie aucun fichier. Les tests sur les appareils cibles et la validation de publication restent nécessaires. Fermer la session de compilation avec ses secrets avant de reprendre les tests de démonstration.
