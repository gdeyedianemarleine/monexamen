# Recette locale des 150 entrées Flutter

Le [registre par entrée](qa-campus.tsv) distingue le repère observé dans l’arbre d’accessibilité, l’action contrôlée et le retour. Une ligne décrit un scénario sur une destination du répertoire. Plusieurs destinations peuvent ouvrir un même composant avec un onglet ou une sélection différente.

## Résultats de la version 0.10.0+11

Le SHA-256 du fichier `main.dart.js` testé est `aa3f9cff91d03466f6ca2450dbdf5b5a4d4fb12e78f4b9a8f55d97115df0361a`.

| Contrôle | Résultat |
| --- | --- |
| Chromium, BAC F2, 390 × 844, catalogue de 541 leçons | 150 ouvertures, actions et retours vérifiés sur un lancement complet |
| Flutter, BAC GC2, écran de 320 × 640 | 150 sélections et retours sans exception |
| Favori E023 → E018 et note E028 | Retrouvés après rechargement et nouvelle connexion |
| E012 et E090, catalogue de 541 leçons | Ouverture de Documents de classe, sélection de 3e BEPC, affichage d’un décompte non nul et retour |
| E026, catalogue de 541 leçons | Deux pages numérisées affichées successivement |
| Droits et persistance | Les contrôles HTTP ont réussi sur les deux tailles de catalogue |

Les deux accès à **Documents de classe** sont visibles sur les captures Chromium à 390 × 844. À 320 × 640, Flutter a vérifié la largeur des deux libellés, la navigation vers la bonne page, les paramètres BAC GC2 et le retour à l’onglet d’origine. Aucun débordement n’a été observé dans ces deux formats. Une tentative de contrôler un titre de document simulé dans le test de mise en page n’a pas retrouvé ce titre. Le test Flutter de navigation contrôle donc les paramètres de la page. La présence du catalogue a été vérifiée séparément dans le navigateur. Le fichier de classe utilisé pour cette vérification ne contenait pas de titre dédié à F2 ou GC2. Les 541 leçons du catalogue de cours et les documents de classe sont deux ensembles distincts.

Le registre et le [bilan JSON](qa-campus.json) proviennent du même lancement avec quatre sessions sur les 541 leçons. Un essai préalable à quatre sessions simultanées a rencontré un refus temporaire du serveur lors de l’inscription et le fichier de la bibliothèque n’était pas encore prêt pour le premier essai du profil. Les parcours concernés ont été relancés avec créations de comptes de test sérialisées et un catalogue local disponible. Le test conserve le plafond de trois calculs de mot de passe simultanés du serveur.

Dans E111, E118, E119, E125 et E126, le contrôle vérifie l’identifiant et l’énoncé dans la réponse à la requête de la fiche, puis la présence de la commande de retour. Lors de la recette précédente, Chromium n’avait pas exposé le texte sélectionnable de l’énoncé dans l’arbre d’accessibilité. La lecture de ce texte par les aides techniques reste à vérifier.

## Rejouer

Utiliser le dossier `public/app` du build live ou indiquer un autre dossier avec `--build`. La suite Python requiert Python 3.11 ou ultérieur, les dépendances du projet, OpenSSL et Chromium. La version testée de Playwright est 1.62.0 avec Chromium 156.0.8078.79. Toutes les commandes partent de la racine du dépôt.

```sh
python -m pip install playwright==1.62.0
python qa_campus.py --continuity --jobs 4 --out "$(mktemp -d)" --images "$HOME/.mission-studio/documents"
cd mobile
flutter test --dart-define=MISSION_LIVE=true test/campus_routes_live_test.dart -r expanded
```

Pour retrouver les effectifs exacts du registre, il faut aussi la même version des fichiers de contenu. Les données du catalogue évoluent indépendamment de Flutter.

Le dossier facultatif `--images` contient le catalogue de classe `classes.json`, le registre `index.json` et un sous-répertoire par identifiant du fichier `assets/documents.json` et une image JPEG numérotée par page. Sans ce dossier, omettre l’option et son chemin. E026 vérifie alors le lien vers la consultation du sujet et E012 et E090 vérifient seulement la navigation vers la bibliothèque. Avec les fichiers locaux, la suite suit le bouton de lecture et attend le rendu de deux pages différentes. Les requêtes de documents sont interceptées par Playwright, servies depuis le disque sans jeton et autorisées dans la politique de contenu du seul serveur de test. Le blocage des autres sorties réseau demeure actif. Cette vérification ne couvre pas l’hébergement public des images.

`--base-only` sélectionne les 375 leçons des deux premiers registres. Sans ce paramètre, le script ajoute les révisions du registre d’extension lorsqu’il existe. L’option `--ids 26,111,118,119,125,126` limite la recette à ces entrées. Chaque exécution nécessite un répertoire de sortie distinct. Il contient les résultats JSON, le tableau `registre.tsv` et les métadonnées du build dans `execution.json`. Un statut de sortie non nul indique une vérification échouée ou incomplète. Les contrôles Python nécessitent les assertions activées.

## Périmètre et preuves

* Le serveur Python utilise HTTPS sur la boucle locale, un certificat éphémère et une base SQLite temporaire. Les clés de test, les comptes et les classes sont créés pour l’exécution. Le catalogue du serveur est initialisé depuis les contenus et registres locaux. Aucun accès aux comptes ni à la base du déploiement.
* Dans Chromium à 390 × 844, chaque session s’authentifie, choisit BAC F2 et vérifie le profil sauvegardé. La suite filtre le répertoire par numéro, vérifie le repère prévu, exerce une commande, puis revient au répertoire. Pour E001, E011, E012 et E090, elle le rouvre depuis le profil. Pour E003 à E006, elle annule la déconnexion et relit le profil. Ces quatre raccourcis ne déclenchent donc pas une nouvelle inscription à chaque passage.
* Les contrôles HTTP complémentaires emploient quatre comptes. Ils vérifient la récupération, l’invalidation de l’ancienne session, la conservation d’un résultat et son cloisonnement, un objectif familial accepté puis révoqué, la remise unique d’une copie, la note du responsable et les refus de lecture ou de notation non autorisées. Ils vérifient aussi le retrait d’adhésion, la réponse du support, la séparation des clés administratives, le rejet d’une révision périmée et la révocation de sessions.
* Dans Flutter à 320 × 640, le test utilise des réponses HTTP simulées, quatre leçons de test et un parcours BAC GC2. Il vérifie chaque sélection par recherche, la pile de navigation, l’onglet ou le nom de route quand il existe, le retour et la conservation du filtre. Les quatre leçons affectées artificiellement à cette série servent exclusivement au test de mise en page.
* Les écrans restreints sont ouverts avec la clé de rôle appropriée, puis reverrouillés. Le test ne valide ni l’ensemble de leurs opérations ni les règles d’exploitation d’une installation publique.

## Limites

Un changement de filtre, une prévisualisation, une annulation et une sauvegarde ne prouvent pas la même chose. La colonne des actions précise ce qui a été exercé. Une sélection de série, un accès à l’épreuve blanche ou le retour vers le choix d’une épreuve ne prouvent pas qu’un examen complet a été composé. Aucun achat réel, envoi de données à un fournisseur externe, enregistrement de voix, capture photo, contrôle des magasins mobiles ou contrôle sur téléphone physique. La recette ne certifie ni l’exactitude pédagogique ni la disponibilité en production.
