# MISSION BEPC & BAC — prototype Flutter, studio et serveur

## Démarrer la version compilée

Décompresser intégralement l’archive puis ouvrir un terminal dans le dossier de ce fichier. Avec Python 3.12, lancer `python3 demo.py` (sous Windows, `py demo.py`). Garder ce terminal ouvert et saisir dans le navigateur de la même machine l’adresse de l’application `http://127.0.0.1:8765/app/` ou du studio `http://127.0.0.1:8765/`. L’ouverture directe du fichier HTML ne charge pas les ressources de Flutter.

Dans **Mes leçons**, sélectionner **Physique-Chimie**, puis **Loi d’Ohm et puissance**. La septième étape propose le circuit interactif. Le laboratoire regroupe les cinq modèles. La recherche de l’accueil ouvre les écrans E001 à E150 par numéro ou par titre. Les 15 parcours sont des prototypes locaux. Utiliser des informations fictives.

Dans le studio, choisir **Cours modèles** pour ouvrir ou adapter une copie, ou **Laboratoire** pour explorer les expériences. La démo permet de créer une leçon et de l’exporter en JSON. Les comptes de publication sont désactivés. Pour tester les publications, arrêter la démo avec Ctrl+C et suivre la section suivante.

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

- 52 leçons originales de démonstration, quatre par discipline. 26 BEPC et 26 BAC. EDHC est proposée ici au BEPC et philosophie au BAC. Ce choix ne détermine pas les matières obligatoires d’une série.
- 104 questions originales corrigées et 26 questions adaptées des pages 28 à 31 du cahier fourni. Le fichier content/ateliers.json associe chaque question à une leçon par son titre. Le générateur prepare.py refuse les titres sans correspondance.
- 52 cartes mémoire et cinq simulations avec commandes, correction locale et explication des hypothèses. Le réseau alimentaire est un modèle fictif. Les résultats du mini-quiz du laboratoire ne comptent pas dans la note de la leçon.
- Les textes sources se trouvent dans content/01 à 13. Le script content/build.py assemble content/lessons.json. Le script prepare.py ajoute les ateliers et les laboratoires, puis écrit mobile/assets/lessons.json. Le studio sert ce document en lecture seule sur /samples.json. Toute copie reste à soumettre et à faire relire avant publication.
- Les leçons produites dans le studio après installation passent par /api/lessons. Elles sont accessibles dans **Mes leçons** après actualisation. Les exercices intégrés aux écrans de démonstration E021 à E030 utilisent le catalogue embarqué. Le cache du lecteur utilise les préférences de l’appareil pour la dernière réponse compatible.

## Périmètre de validation

Les comptes, la voix, l’OCR, le dialogue IA, les annales, les paiements et les données de gestion sont des simulations. Les lecteurs de médias utilisent des transcriptions et du texte paginé. Les écrans E101 à E150 utilisent une session locale. Le studio de publication relié au serveur est accessible à la racine du site. Les clés auteur et relecteur ne constituent pas une gestion des identités de production. Ne pas exposer ce serveur sur Internet.

Les programmes DPFC par classe, série, option et semaine sont à inventorier et à faire valider par des enseignants. Le cahier de relecture n’est pas une attestation de couverture du programme national. Les lanceurs Android et iOS ne sont pas fournis. Aucune signature de boutique ni publication distante ne fait partie de cette version.
