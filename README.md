# MISSION BEPC & BAC — prototype Flutter, studio et serveur

[MISSION Intégrale pour Android · Parcours, documents et compilation hors ligne](docs/integrale.md)

[Lecteur de démonstration hors ligne, sans compte ni paiement](offline/README.md)

## [Livres de révision, examens et jeux chronométrés](docs/livres.md)

## [Séries G1 et G2 · Annales, corrigés et contenus techniques](docs/annales-gestion.md)

## [Neuf cahiers de terminale et 40 nouvelles activités](docs/specialites.md)

## Version 0.10.0 · [Bibliothèque, cours, studio et tests](docs/0.10.md)

## Version 0.9.0 · [Les 150 parcours, six séries et le laboratoire](docs/0.9.md)

## Version 0.8.0 · [Parcours personnalisé, évaluations et laboratoire 3D](docs/parcours.md)

## Version 0.7.0 · Révisions et espaces partagés

Le [registre pédagogique](docs/validation.md) distingue 264 correspondances directes et 39 activités d’appui dans 13 disciplines. Les 303 révisions originales incluent 12 remplacements. Aucun visa institutionnel n’est revendiqué. Les [espaces partagés](docs/community-live.md) fonctionnent sur invitation. Consulter les [contrôles techniques](docs/audit.md) et la [recette sur appareils](docs/appareils.md) avant tout élargissement du pilote.

## Version 0.6.0 · Services connectés

[Application Web](https://monexamen.vercel.app/app/) · [Console pédagogique](https://monexamen.vercel.app/console.html) · [Déploiement et limites](docs/vercel.md) · [Assistance](docs/support.md) · [Paiement](docs/billing.md)

La version connectée utilise PostgreSQL sur Vercel et isole les parcours de démonstration. Les cours réservés sont contrôlés côté serveur. Les achats sont désactivés par défaut. La recette locale conserve les 150 vues.

## Version 0.5.0 · Solutions MISSION et parcours de révision

Dans **Annales → BAC → Solutions MISSION**, 57 fiches donnent accès à 28 propositions originales de correction et à 12 planches graphiques. La banque du studio les propose dans le type **Corrigé**. Les contenus restent à valider. Les scans de physique appliquée F2 2010 et 2016 ne permettent pas tous les calculs numériques. Les [recherches concernant GC2](docs/gc2.md) restent ouvertes.

La nouvelle présentation privilégie les raccourcis de révision, les illustrations vectorielles et les retours de quiz. L’utilisateur peut réduire les mouvements depuis les réglages d’accessibilité du système.

Pour tester le [studio super administrateur](docs/banque.md), lancer `python3 studio.py` dans un terminal privé. Ouvrir http://127.0.0.1:8765/ et saisir la clé temporaire du super administrateur dans **Connexion**. La banque reçoit des PDF, des fichiers Word et du texte. Elle crée des exercices, devoirs, quiz et jeux révisables. Voir les [outils d’extraction et limites](docs/banque.md#configuration-et-limites).

Consulter [la procédure de qualification](docs/pilote.md) avant tout essai réseau. La recette permet une sauvegarde volontaire des résultats en E013 et la dictée dans les navigateurs compatibles en E057. Les écrans E041 à E046 distinguent les [références DPFC et leurs corrections](docs/epreuves.md) des sujets de session référencés sur Fomesoutra. Consulter la [couverture par série](content/dpfc/couverture_epreuves.csv). Le lecteur pilote restreint la diffusion aux versions publiées et inscrites au registre de validation. Aucun contenu ne dispose d’un visa institutionnel fourni avec le projet.

## Choisir une version

- [Android](mobile/ANDROID.md) compile un APK avec signature de test. Les leçons sont intégrées. Sur une machine de développement reliée en USB, lancer le serveur de publication puis utiliser `adb reverse tcp:8765 tcp:8765` pour utiliser les comptes et le studio depuis le téléphone.
- [iOS](mobile/ios/README.md) cible le simulateur et l’archive non signée. Une archive sans signature ne permet pas une installation directe sur un iPhone.
- [GitHub Actions](https://github.com/gdeyedianemarleine/monexamen/actions) indique les compilations et leurs résultats par commit. Télécharger les artefacts uniquement après réussite.
- [Documentation élève](docs/student.md), [outils, examens et achats](docs/tools.md), [familles, enseignants et administration](docs/community.md) décrivent les fonctions et limites des 150 écrans.

## Démarrer la version Web compilée

Décompresser intégralement l’archive puis ouvrir un terminal dans le dossier de ce fichier. Avec Python 3.12, lancer `python3 demo.py` (sous Windows, `py demo.py`). Garder ce terminal ouvert et saisir dans le navigateur de la même machine l’adresse de l’application `http://127.0.0.1:8765/app/` ou du studio `http://127.0.0.1:8765/`. L’ouverture directe du fichier HTML ne charge pas les ressources de Flutter.

Dans **Mes leçons**, sélectionner **Physique-Chimie**, puis **Loi d’Ohm et puissance**. La septième étape propose le circuit interactif. Le laboratoire regroupe les cinq modèles. La recherche de l’accueil ouvre les écrans E001 à E150 par numéro ou par titre. Les 15 parcours sont des prototypes locaux. Utiliser des informations fictives.

Dans le studio, choisir **Cours modèles** pour ouvrir ou adapter une copie, ou **Laboratoire** pour explorer les expériences. La démo permet de créer une leçon et de l’exporter en JSON. Les comptes de publication sont désactivés. Les comptes élèves de cette démo sont temporaires et disparaissent à l’arrêt du serveur. Les préférences du navigateur peuvent persister. Pour tester les publications, arrêter la démo avec Ctrl+C et suivre la section suivante.

## Architecture

Le studio web compose des documents JSON. Le serveur Python les valide et conserve les versions dans SQLite. Le lecteur web et le lecteur Flutter interprètent les mêmes blocs. Une actualisation du catalogue récupère les publications sans compilation. Une leçon ouverte conserve sa version pendant la lecture.

## Tester le circuit de publication

Depuis la racine avec Python 3.12, saisir deux clés distinctes dans Bash. Les choisir en ASCII et les garder pour les connexions dans le studio. Ne pas les ajouter au dépôt.

```bash
read -rs -p "Clé auteur : " MISSION_AUTHOR
echo
read -rs -p "Clé relecteur : " MISSION_REVIEWER
echo
export MISSION_AUTHOR MISSION_REVIEWER
python3 server.py
```

Ouvrir `http://127.0.0.1:8765/` sur la même machine. La base locale est `mission.sqlite`, modifiable avec MISSION_DB. L’exemple de Bouaké est un support de démonstration inédit, sans validation institutionnelle et sans publication automatique.

1. Dans **Studio**, tester l’exemple ou créer une nouvelle leçon. Choisir la discipline, l’examen, la compétence et la source. Ajouter des blocs en bas de la liste. Utiliser les flèches ou le glisser-déposer pour les déplacer. Le bouton du bloc synchronise l’aperçu.
2. Se connecter avec la clé auteur. Enregistrer, puis soumettre. Les modifications locales doivent être enregistrées explicitement. Le serveur exige une situation, un objectif, une activité évaluée, le contenu, les métadonnées et les corrections. Les autres étapes du parcours modèle restent facultatives dans ce prototype.
3. Se déconnecter et se connecter avec la clé relecteur. Ouvrir la leçon, comparer les documents JSON, tester les questions et publier ou renvoyer avec un motif.
4. Se déconnecter et ouvrir la bibliothèque publique. Pour vérifier les mises à jour, modifier la leçon comme auteur et répéter la relecture. La version précédente reste publique jusqu’à la nouvelle publication.

## Comptes élèves

E004 crée un profil pseudonyme. L’élève conserve le code long affiché une seule fois pour la récupération E006. L’API POST /api/accounts protège le mot de passe avec scrypt et un sel individuel. Les sessions expirent après douze heures. Le service invalide les anciennes sessions et renouvelle le code lors d’une récupération. Aucun code n’est envoyé par SMS ou courriel. Le profil élève n’accorde aucun droit éditorial. La base du serveur de publication persiste sur disque.

Les notes et résultats sont locaux, non chiffrés et sans synchronisation entre appareils. Ne pas utiliser de données personnelles réelles dans cet environnement de développement.

## Contrat et extension

Voir [le registre](web/catalog.json) et [la leçon complète](web/example.json). Le champ schema vaut 1 pour la leçon et chaque bloc. Un identifiant de bloc est unique dans le document. Conserver les identifiants lors du réordonnancement. Les chaînes sont du texte brut. Aucun script fourni par les auteurs n’est exécuté.

| Type | Données en plus de data.text | Paramètres |
| --- | --- | --- |
| Narration et consignes | Aucun | Objet vide |
| card | answer | Objet vide |
| lab | Consigne | model parmi ohm, projectile, derivative, lens, foodweb |
| scale | Aucun | factor entier de 1 à 1 000 |
| choice, boolean | options, answer (indice à partir de zéro), feedback | points de 1 à 100 |
| gap | answer (texte), feedback | points de 1 à 100 |

Chaque bloc comprend aussi alt, chaîne facultativement vide. Le score est formatif et limité à la session. Les réponses sont accessibles au lecteur. Ne pas utiliser pour un examen sécurisé. La reprise mémorise le bloc par leçon et version sur cet appareil.

- GET /api/lessons renvoie lessons avec id, version et content. Sans authentification, seule la dernière publication de chaque leçon est visible.
- POST /api/validate contrôle le format d’un document importé en mode brouillon.
- POST /api/lessons reçoit action, id, revision, content et note. Pour une création, id est vide et revision vaut 0. Les écritures utilisent Authorization Bearer. L’auteur peut effectuer save et submit. Le relecteur peut effectuer return et publish. Le serveur reprend le document soumis, ignore les changements de contenu du relecteur et rejette les conflits avec le statut 409.
- Pour un type inédit, mettre à jour le registre, le validateur Python, le formulaire, les deux lecteurs et les tests avant publication. Les lecteurs v1 ne téléchargent pas de code. Prévoir une négociation des versions avant de diffuser un second schéma.

## Tests

```bash
python3 -m unittest -v
# Avec le module Python playwright et chromium dans le PATH
python3 smoke.py
python3 smoke_lab.py
python3 smoke_flutter.py  # après compilation Web
```

Le parcours Chromium utilise une base temporaire, des clés aléatoires et un serveur éphémère. Il vérifie notamment le résultat du quiz et la reprise après actualisation en largeur 375 px.

## Compiler Flutter Web depuis les sources

La cible testée est Flutter 3.38.9 avec Dart 3.10.8. Le dossier mobile/build/web est fourni dans le ZIP de démonstration et ignoré par Git. La version Web utilise l’API de la même origine. Le serveur fournit le chemin /app/ et les ressources de CanvasKit. La CI dans .github/workflows/flutter.yml prépare également un artefact Web.

```bash
python3 content/build.py
python3 prepare.py
python3 -m unittest -v
cd mobile
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release --base-href /app/ --no-web-resources-cdn --no-pub
cd ..
python3 demo.py
```

Pour reproduire les 150 captures de la première vue à 375 × 812 pixels logiques depuis mobile, lancer `flutter test --dart-define=MISSION_GALLERY=build/gallery test/screens_test.dart`. Un test d’affichage par écran vérifie le rendu de la vue initiale. Les tests de parcours couvrent une sélection d’interactions.

## Couverture pédagogique

Les [19 publications de la DPFC](content/dpfc/sources.csv) pour le secondaire ivoirien 2026–2027 ont servi à établir un [index de travail](content/dpfc/progression.csv). Depuis Mes leçons, choisir une discipline puis Progressions DPFC. Chaque groupe de notions donne accès à l’adresse du PDF et à la page utile. La sélection d’une série suit les intitulés publiés. Les mentions générales ne prouvent pas une obligation d’examen.

- [303 activités et leur correspondance pédagogique](content/dpfc/catalogue.csv), dont 118 BEPC et 185 BAC. Les 146 leçons sont complétées par 157 révisions accessibles depuis les progressions. Chaque révision approfondit un point du groupe associé avec un exemple et une question corrigée. Les 94 nouvelles leçons précisent leur source. Sur les 52 cours initiaux, 20 travaillent un point repéré, 20 apportent un appui et 12 demandent encore un rapprochement avec le niveau visé.
- 475 questions avec correction, dont 26 adaptées du cahier fourni. Les 303 cartes mémoire et les cinq mini-quiz des simulations sont comptés séparément.
- Le fichier content/lessons.json correspond au premier fonds de 52 cours. Le script prepare.py ajoute les activités, les questions et les leçons issues de content/histoire.tsv , content/additions et content/revisions, puis écrit les ressources Flutter. Régénérer ensuite la matrice par `python3 catalogue.py`.
- Le compteur de 157 groupes dans l’index est un regroupement éditorial. Ce chiffre ne correspond ni au nombre de séances officielles ni à un dénominateur pour calculer un taux de couverture. Faire relire les cours et les corrigés, série par série, avant diffusion. Aucun agrément institutionnel n’est revendiqué.

## Limites de déploiement

Le studio web et les écrans enseignant accèdent au serveur. Les nouveaux cours publiés s’affichent dans Mes leçons après actualisation. Les exercices et la recherche locale utilisent la bibliothèque embarquée. Les rôles éditoriaux utilisent deux clés de test partagées. Les espaces administratifs, les paiements et les classements collectifs n’opèrent pas sur un service de production. La recherche locale cite les leçons. Les médias et les fonctions vocales utilisent du texte. Les identités, droits parentaux, prestataires et autorisations de diffusion restent à mettre en place avant déploiement. Ne pas exposer ce serveur de développement sur Internet.
