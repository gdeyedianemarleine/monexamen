# Vérification iOS de MISSION BEPC & BAC

Ce lanceur Swift et son projet Xcode proviennent de Flutter 3.38.9. Il cible iOS 13 ou ultérieur. L’identifiant provisoire est `ci.missionbepcbac.missionReader`. Aucune équipe de signature n’est configurée. Les icônes et l’image de lancement initiales sont celles du modèle Flutter.

## Contrôle portable

À la racine du dépôt, exécuter `python3 mobile/ios/verify_ios.py`. Le contrôle vérifie les propriétés de Runner, les schémas XML, les références des cibles, les dimensions des icônes et les configurations Flutter et CocoaPods. Il ne produit aucun binaire.

## Construction sur Mac

Installer Flutter 3.38.9, Xcode avec un simulateur iPhone disponible, CocoaPods et Python 3. Activer les outils de ligne de commande de Xcode et accepter sa licence. Depuis la racine, exécuter cette commande.

```bash
bash mobile/ios/build_ios.sh
```

La variable facultative `MISSION_API` peut indiquer une URL HTTPS publique complète pour le catalogue, sans identifiants. Elle est intégrée à l’application. Par défaut le lecteur utilise le catalogue local intégré et tente aussi une synchronisation sur le port 8765 de la machine locale. Sur un appareil physique, cette adresse désigne l’appareil lui-même.

Le script exécute les contrôles Flutter, compile pour le simulateur, sélectionne un iPhone disponible et lance le test XCTest `testBundledCurriculum`. Ce test vérifie le nom de l’application et les leçons embarquées des treize disciplines dans le processus natif. Le script compile ensuite une archive pour appareil sans signature. Il contrôle la plateforme, l’exécutable Mach-O et l’identité des ressources pédagogiques des deux variantes.

Après réussite, les fichiers attendus sous `mobile/build/ios/` sont les suivants.

- `mission-simulateur.zip` contient Runner.app pour le simulateur.
- `mission-archive-non-signee.zip` contient Runner.xcarchive pour contrôle dans Xcode.

Le workflow GitHub Actions `Validation iOS` exécute ce même script sur macOS à la demande ou lorsqu’une proposition de modification concerne le code mobile ou le workflow. Ses résultats sont conservés sept jours. Il ne soumet rien à l’App Store.

Flutter 3.38.9 interrompt l’export après l’archive avec `--no-codesign`. Pour distribuer une IPA, il reste à remplacer les ressources provisoires, à enregistrer l’identifiant de l’application, à sélectionner une équipe Apple Developer et à configurer les certificats et profils dans Xcode. Les secrets de signature doivent rester en dehors du dépôt.

## Signature sur un Mac provisionné

Le [guide des appareils et de la distribution](../../docs/appareils.md) décrit les contrôles de profil et d’identité, la recette physique sur iPhone et l’export local d’une IPA signée avec `distribute.py`. La chaîne sans signature ci-dessus reste indépendante.
