# APK Android de démonstration

Le module Android utilise `ci.missionbepcbac.mission_reader`. Le type de compilation release produit un code Dart compilé à l’avance et une **signature de test**. Aucun identifiant de distribution ni fichier de clés ne fait partie des sources. Pour une soumission au Play Store, remplacer la configuration de signature de démonstration et gérer séparément les clés de distribution.

## Utiliser la version locale

Le catalogue embarqué et les interactions locales sont accessibles sur l’appareil. La synchronisation et les comptes serveur ont besoin de l’API Python. Par défaut, l’application contacte le port 8765 de l’appareil. Pour tester avec le serveur lancé sur le poste de développement et un appareil Android de test déjà autorisé, exécuter ces commandes depuis le dossier mobile.

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb reverse tcp:8765 tcp:8765
adb shell am start -n ci.missionbepcbac.mission_reader/.MainActivity
```

Si le paquet existant porte une autre signature, Android refuse la mise à jour. Conserver les données avant toute suppression éventuelle. Le transfert de port disparaît au débranchement. Pour le retirer manuellement, utiliser `adb reverse --remove tcp:8765`.

## Recompiler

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
