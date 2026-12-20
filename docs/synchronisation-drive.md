# MISSION · Publier une activité depuis Drive

## Pour l’enseignant

1. Réserver le dossier partagé à des contenus pédagogiques autorisés à la diffusion publique. Limiter l’écriture aux enseignants de confiance. Retirer les noms d’élèves, photos de classe, numéros, signatures et coordonnées. La détection automatique peut laisser passer des données personnelles.
2. Déposer un fichier par notion. Ranger par exemple le fichier dans `Troisième/Physique-Chimie/Lentilles.docx`, `Terminale/D/Mathématiques/Probabilités.pdf` ou `Terminale/F2/Électronique/Circuit.txt`. Éviter de classer un dossier Terminale dans Troisième. Ne pas indiquer de séries contradictoires dans le document. L’intitulé du fichier seul peut aussi inclure le niveau, la série et la matière.
3. Rédiger plusieurs phrases complètes et autonomes, avec les notions à travailler. Le moteur construit deux à cinq ateliers pour chaque support exploitable. Chaque atelier contient une explication, une carte à retourner, un quiz à choix, un exercice à compléter et une synthèse. Les jeux puisent leurs questions dans ces mêmes contenus. Le moteur utilise des modèles pédagogiques, des applications numériques et, pour les extraits sans modèle dédié, du rappel de vocabulaire et de la remise en ordre. Ces activités automatiques nécessitent une relecture pédagogique.
4. Le robot vérifie le dossier à 00 h 17, 06 h 17, 12 h 17 et 18 h 17, heure d’Abidjan. GitHub peut différer une exécution. Pour démarrer immédiatement, ouvrir [Drive vers les ateliers](https://github.com/gdeyedianemarleine/monexamen/actions/workflows/drive-sync.yml), puis choisir **Run workflow**, branche **main**.
5. Installer MISSION Banque 0.13.0 une fois sur la version 0.12.0, sans désinstallation. Ouvrir l’application une première fois pour enregistrer la tâche Android. Il n’est plus nécessaire de toucher le bouton d’actualisation. Android vérifie le manifeste au démarrage, au retour dans l’application puis environ toutes les six heures en arrière-plan si le réseau est disponible. Une économie de batterie, un arrêt forcé ou l’absence de réseau peuvent retarder la réception. La collecte serveur et la réception sur l’appareil ont des horaires indépendants.
6. Choisir le niveau et la série habituels. Les cours, les ateliers et les fiches de révision s’actualisent automatiquement. Le lot déjà reçu reste lisible hors ligne. L’APK de test et la clé locale ne sont pas des signatures de distribution commerciale.

## Contenu de la mise à jour

Le manifeste public `offline/bank-feed.json` indique la taille et l’empreinte SHA-256 du lot. Quand son contenu change, le téléphone télécharge le lot complet, contrôle sa taille, son empreinte et son format, puis remplace le cache Android. Les originaux, les transcriptions OCR privées et les brouillons ne sont pas publiés. L’édition privée conserve les transcriptions locales des 177 supports. Les fiches générées sont fusionnées avec elles à partir du registre. Le retrait d’un document enregistré retire sa fiche de l’affichage au prochain inventaire réussi. Les annales BEPC reçoivent le titre, la matière, la session et une méthode de relecture. La diffusion des fac-similés, des transcriptions intégrales corrigées ou des documents privés n’est pas automatisée.

Les documents ajoutés ensuite donnent lieu à de nouvelles fiches et activités sans modifier le code. Plusieurs supports peuvent renvoyer au même atelier. Le flux de compatibilité des ateliers de la version 0.12 reste limité à 2 Mo et nécessite une actualisation manuelle sur cette ancienne édition.

## Vérifier ou corriger

Dans le dernier passage de GitHub Actions, consulter « Collecter et transformer ». Les compteurs concernent les fichiers. Plusieurs fichiers identiques peuvent produire une seule activité.

- **reserved** désigne les variantes ou documents du lot initial réservés au studio.
- **published** désigne les sources des ateliers générés.
- **classification** demande de préciser le niveau, la série ou la matière.
- **relecture** indique un extrait inexploitable, un risque de données personnelles ou un format pédagogique invalide.
- **extraction**, **unavailable** ou **unsupported** indiquent un fichier illisible, inaccessible ou non pris en charge.

Pour réessayer, corriger puis enregistrer le fichier dans Drive. Une suppression retire l’atelier généré au prochain inventaire réussi, si aucun doublon ne le fournit encore. Une indisponibilité temporaire conserve la version diffusée. Le catalogue historique reste distinct. Un retrait ne peut pas effacer les versions déjà téléchargées hors ligne ni l’historique Git public.

## Exploitation

Le secret GitHub Actions MISSION_DRIVE_FOLDER contient l’identifiant du dossier partagé en lecture. Le robot dépend de la disponibilité de la vue publique de Google Drive. Les dossiers vides ou illisibles peuvent interrompre une collecte. Formats admis selon disponibilité du texte ou de la reconnaissance optique : PDF, DOC, DOCX, DOTX, TXT UTF-8, JPEG, PNG, WebP et Google Docs exportables en DOCX. Décompresser les ZIP avant dépôt. Limites de cette édition : 64 Mio par fichier, 1 200 pages PDF, 5 millions de caractères, 1 000 fichiers, 5 000 ateliers, 12 Mio pour les ateliers et 24 Mio pour la banque entière.

Le dépôt public reçoit uniquement les ateliers, qui peuvent inclure des extraits, et le registre technique des empreintes et statuts. Le traitement par GitHub Actions utilise un espace éphémère. Pour retrouver le détail nominatif des erreurs, lancer dans une copie de travail privée, avec la variable MISSION_DRIVE_FOLDER déjà renseignée, la commande suivante et consulter report.json dans le dossier choisi. Ne jamais publier ce rapport.

```sh
python3 -m ops.drive_sync --inbox ../mission-import-prive
```

Le traitement vérifie les en-têtes de version puis le contenu si nécessaire. Un fournisseur peut tarder à signaler certaines modifications. Si le lot dépasse les limites du client ou si la collecte échoue, la dernière version publiée reste disponible. Vérifier périodiquement la planification, que GitHub peut suspendre après 60 jours d’inactivité du dépôt public.

## Vérifier les contenus d’une publication

La mise à jour de décembre comprend deux ateliers de révision originaux pour chacune des séries B, F, F1, F2, F3, F4, G1, G2 et GC2. Ils sont indépendants du dossier Drive. Par exemple, le titre « Comparer deux remises successives » est visible en série B après réception de ce lot. Les exercices originaux ne constituent ni une annale officielle ni un visa institutionnel.

Depuis la racine du dépôt à jour, avec le SDK Dart et la bibliothèque Python openpyxl, générer un classeur de relecture hors dépôt avec la commande suivante.

```sh
python3 ops/review_bank.py ../Relecture.xlsx
```

Le rapport vérifie le rattachement des fiches aux ateliers et utilise les mêmes filtres de classe que l’application. Les onglets Ateliers, Fiches et Cours permettent de consigner les décisions pédagogiques. Les avis restent dans le classeur. Ils ne sont pas transmis à GitHub.

Le contrôle automatisé [Banque Android en arrière-plan](https://github.com/gdeyedianemarleine/monexamen/actions/workflows/bank-device.yml) utilise une copie dont les transcriptions privées ont été retirées. La branche qa-sync-013 sert uniquement à ce test. Le test vérifie d’abord que le profil de troisième ne dispose d’aucune fiche, puis réactive le réseau après avoir quitté l’application. Au redémarrage hors ligne, la liste doit contenir le nombre attendu de fiches BEPC du flux et permettre d’ouvrir une annale.
