# Banque pédagogique • Guide du studio 0.4

## Découvrir le studio sur son ordinateur

Décompresser le projet et ouvrir un terminal privé dans son dossier. Lancer `python3 studio.py` avec Python 3.12. Sous Windows, utiliser `py studio.py`. Le terminal affiche trois clés aléatoires pour cet essai local. Elles changent au prochain démarrage. Les documents et les cours restent dans le fichier personnel `~/.mission-studio/atelier.sqlite`. Protéger ce fichier et ses sauvegardes.

1. Ouvrir [le studio local](http://127.0.0.1:8765/) et cliquer sur **Connexion**. Utiliser la clé du super administrateur. La **Base pédagogique** s’ouvre.
2. Choisir **Importer**, renseigner le titre, la matière, le niveau, la série et la référence. Préférer une référence courte, sans données privées. Vérifier les droits de réutilisation et retirer toute donnée personnelle. Sélectionner le fichier avant de confirmer les droits.
3. Cliquer sur **Extraire le texte** ou coller un extrait. Dans **Annales référencées**, on peut aussi reprendre une fiche et choisir **Extraire depuis la source**. Seules les URL du catalogue validé sont éligibles. Le téléchargement porte sur le fichier entier, parfois commun à plusieurs épreuves. Isoler les bonnes pages et supprimer les en-têtes, les distracteurs de QCM et les légendes hors contexte. Relire les formules, figures, tableaux, accents et manuscrits.
4. Enregistrer la ressource. Dans **Ressources**, sélectionner de un à dix documents, modèles ou cours publiés de même discipline et même examen. Vérifier soi-même la compatibilité entre séries. Demander entre une et dix questions, au moins une par support.
5. Choisir **Exercice**, **Devoir**, **Quiz** ou **Jeu**. Cliquer sur **Générer le brouillon**. Réviser le contenu dans le studio, tester les questions et le bilan dans l’aperçu élève. Enregistrer ou soumettre pour relecture.
6. Se déconnecter. Le relecteur ouvre la bibliothèque avec sa propre clé, contrôle les sources, les réponses et les droits puis publie ou renvoie la leçon. Les documents privés restent dans la banque. La publication diffuse tout le texte du brouillon, extraits, réponses et mentions de sources inclus.
7. Ouvrir **Mes leçons** dans [l’application Web compilée](http://127.0.0.1:8765/app/), puis actualiser la bibliothèque. Sur mobile, le lecteur doit être relié au même serveur. Une mise à jour du contenu ne nécessite pas de nouvelle compilation.

## Construire une activité précise

Dans Word ou dans la zone de texte, utiliser une ligne par notion. Séparer les trois éléments par une barre verticale. Voici un exemple pour les sciences.

```text
Question | Réponse | Explication
Quel organe propulse le sang dans les vaisseaux ? | cœur | Les contractions du cœur font circuler le sang dans le corps.
Quel vaisseau conduit le sang du cœur vers les organes ? | artère | Le sens du trajet par rapport au cœur distingue une artère d’une veine.
Quel vaisseau ramène le sang vers le cœur ? | veine | Les veines conduisent le sang vers le cœur, quelle que soit sa teneur en oxygène.
```

Le générateur local donne priorité à ces lignes et aux questions déjà rédigées dans les cours. Avec du texte libre, il sélectionne des extraits et propose des mots manquants. Il ne résout pas une épreuve mathématique à partir d’un scan. Une proposition de terme peut rester ambiguë. Pour les calculs, indiquer l’unité et la forme exacte de la réponse. Les exercices offrent des aides selon les supports. Les devoirs présentent des questions notées. Les quiz proposent des choix quand des distracteurs sont disponibles. Le jeu **Mots mystères** utilise des anagrammes, des indices et des points progressifs. Prévoir des réponses alphabétiques de 3 à 32 lettres. Le bilan restitue les explications ou les extraits à mémoriser. Remplacer les passages peu instructifs avant diffusion.

## Configuration et limites

Le lanceur de démonstration réserve les trois clés à un essai individuel. Pour des rôles séparés, utiliser `server.py` avec les variables d’environnement `MISSION_AUTHOR`, `MISSION_REVIEWER` et `MISSION_SUPERADMIN`. La troisième clé doit comporter 32 à 128 caractères ASCII visibles, distincte des deux autres. Si elle est absente, le rôle est désactivé. Le studio reste sur la machine locale. Le lecteur restreint en mode controlled n’expose pas la banque. Le serveur de démonstration en lecture seule `demo.py` ne permet pas cet accès.

Le DOCX et le texte collé fonctionnent avec Python seul. Pour les PDF texte, les anciennes versions de Word et les scans, installer les utilitaires requis. Sous Debian ou Ubuntu, la commande est la suivante.

```sh
sudo apt-get install poppler-utils antiword tesseract-ocr tesseract-ocr-fra
```

Taille maximale de 8 Mio par fichier, 100 pages PDF dont 15 pages à reconnaître, 45 secondes de traitement, 200 000 caractères par ressource et 600 000 par sélection. Scinder les recueils volumineux. Les fichiers originaux sont temporaires. Le texte relu est conservé dans SQLite. Supprimer une source ne retire pas ses extraits des leçons déjà enregistrées. Le journal interne conserve identifiants, opérations, dates et empreintes. Pour un usage institutionnel, prévoir des comptes nominatifs, une politique d’accès, des sauvegardes et un environnement isolé et à jour pour les convertisseurs.
