# MISSION Banque · édition Android de test

## Parcours élève

Choisir Troisième ou Terminale et sa série. Dans Profil, ouvrir Banque pédagogique. Filtrer par matière, type et année, ou chercher par titre. Pour le partiel de physique-chimie, saisir « partiel 14 » puis ouvrir le sujet ou son barème. Le sommaire recherche aussi dans le texte de chaque passage. Les brouillons et les sections travaillées restent en mémoire tant que le support est ouvert. Utiliser « Relire ma copie » avant de le quitter.

Les 64 annales datées du BEPC sont également accessibles depuis Annales, par session puis matière. Le bouton « Travailler le sujet » ouvre le texte. Les autres références du catalogue n’ont pas toutes une transcription. Les années 2019 à 2021 manquent dans ce lot. Les autres sessions sont partielles.

Le mode de mémorisation masque puis révèle un passage. Les questions à choix demandent de retrouver le mot exact de l’extrait. Les énoncés libres n'ont pas de note automatique. Les exercices, jeux et devoirs utilisent les questions disponibles et les leçons associées. Les liens entre supports et leçons sont thématiques. Les transcriptions automatiques exigent une relecture pour les tableaux, cartes, symboles et valeurs numériques.

## Studio privé

Conserver MISSION-Studio.sqlite3 en lieu sûr. Il contient les originaux, les identifiants Drive et des textes avant filtrage, potentiellement nominatifs. Il n’est ni chiffré ni destiné à une diffusion publique. Ouvrir une copie avec DB Browser for SQLite. Les tables inventory et originals assurent le suivi des fichiers et doublons. sources.visible vaut 1 pour les supports de la banque élève. ocr_review consigne les 24 pages peu lisibles. paper_pages relie les 64 énoncés aux pages des 35 originaux. Les numéros de page commencent à 1, les positions des sections et des bonnes réponses à 0.

```sql
SELECT year, subject, title FROM sources
WHERE level='BEPC' AND kind='Annale'
ORDER BY year DESC, subject, title;

SELECT s.title, f.ordinal+1 AS section, f.body
FROM search AS f JOIN sources AS s ON s.id=f.source_id
WHERE search MATCH 'lentille' AND s.visible=1 AND s.level='BEPC'
LIMIT 20;
```

## Reconstruire les textes hors ligne

Depuis la racine des sources, exécuter avec Python 3.12 dans un dossier privé. La destination doit être nouvelle.

```sh
python3 ops/bank_restore.py ../MISSION-Studio.sqlite3 ../textes-verifies
```

Vérifier le contenu et remplacer le lot JSON complet de mobile/assets/bank/ par celui de textes-verifies en conservant README.txt. Ne jamais ajouter le lot privé au dépôt public. Pour corriger une transcription, modifier sections.body sur une copie, synchroniser search.body pour le même source_id et ordinal, puis réviser les questions associées dans quizzes. Le script vérifie la présence des réponses dans les extraits. Les leçons associées sont fournies dans les catalogues Flutter. Depuis la version 0.13, les mises à jour pédagogiques s’appliquent automatiquement. Voir [le guide Drive](synchronisation-drive.md). Cette reconstruction locale reste utile pour les transcriptions privées intégrales.

```sh
cd mobile
flutter pub get
flutter test --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_WORKSHOP_SYNC=true test/*offline*test.dart
MISSION_ANDROID_MODE=offline flutter build apk --release --dart-define=MISSION_OFFLINE=true --dart-define=MISSION_WORKSHOP_SYNC=true
cd ..
bash ops/offline_apk.sh dist
```

Le paquet autonome de test utilise une signature Android Debug. Conserver la clé localement pour les mises à jour. Les filtres de classe limitent le parcours affiché. Ils ne chiffrent pas les ressources de l’APK.
