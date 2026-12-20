# MISSION · Publier une activité depuis Drive

## Pour l’enseignant

1. Réserver le dossier partagé à des contenus pédagogiques autorisés à la diffusion publique. Limiter l’écriture aux enseignants de confiance. Retirer les noms d’élèves, photos de classe, numéros, signatures et coordonnées. La détection automatique peut laisser passer des données personnelles.
2. Déposer un fichier par notion. Ranger par exemple le fichier dans `Troisième/Physique-Chimie/Lentilles.docx`, `Terminale/D/Mathématiques/Probabilités.pdf` ou `Terminale/F2/Électronique/Circuit.txt`. Éviter de classer un dossier Terminale dans Troisième. Ne pas indiquer de séries contradictoires dans le document. L’intitulé du fichier seul peut aussi inclure le niveau, la série et la matière.
3. Rédiger quelques phrases complètes, ponctuées et autonomes. Préférer du texte natif. Un fichier produit au maximum un atelier. Le moteur choisit un passage, une notion et un exemple calculé si une règle est disponible. Il utilise sinon des questions de rappel à partir de l’extrait. Le résultat comporte une leçon, une carte à retourner, une question à choix, une réponse libre courte et une synthèse. Les questions alimentent les modes Exercices, Devoirs et Jeux de l’application.
4. Le robot vérifie le dossier à 00 h 17, 06 h 17, 12 h 17 et 18 h 17, heure d’Abidjan. GitHub peut différer une exécution. Pour démarrer immédiatement, ouvrir [Drive vers les ateliers](https://github.com/gdeyedianemarleine/monexamen/actions/workflows/drive-sync.yml), puis choisir **Run workflow**, branche **main**.
5. Dans MISSION Banque 0.12.0, choisir la classe, ouvrir **Ateliers** et toucher **Actualiser les ateliers** avec une connexion Internet. Rechercher la matière ou le titre. Une fois téléchargées, les activités restent utilisables hors connexion. Le bouton met à jour la liste des ateliers et les questions de pratique. Le texte intégral de la rubrique Banque pédagogique reste celui de l’installation.

## Vérifier ou corriger

Dans le dernier passage de GitHub Actions, consulter « Collecter et transformer ». Les compteurs concernent les fichiers. Plusieurs fichiers identiques peuvent produire une seule activité.

- **initial** désigne les fichiers du lot historique déjà traité séparément.
- **published** désigne les sources des ateliers générés.
- **classification** demande de préciser le niveau, la série ou la matière.
- **relecture** indique un extrait inexploitable, un risque de données personnelles ou un format pédagogique invalide.
- **extraction**, **unavailable** ou **unsupported** indiquent un fichier illisible, inaccessible ou non pris en charge.

Pour réessayer, corriger puis enregistrer le fichier dans Drive. Une suppression retire l’atelier généré au prochain inventaire réussi, si aucun doublon ne le fournit encore. Une indisponibilité temporaire conserve la version diffusée. Le catalogue historique reste distinct. Un retrait ne peut pas effacer les versions déjà téléchargées hors ligne ni l’historique Git public.

## Exploitation

Le secret GitHub Actions MISSION_DRIVE_FOLDER contient l’identifiant du dossier partagé en lecture. Le robot dépend de la disponibilité de la vue publique de Google Drive. Les dossiers vides ou illisibles peuvent interrompre une collecte. Formats admis selon disponibilité du texte ou de la reconnaissance optique : PDF, DOC, DOCX, DOTX, TXT UTF-8, JPEG, PNG, WebP et Google Docs exportables en DOCX. Décompresser les ZIP avant dépôt. Limites de cette édition : 64 Mio par fichier, 1 200 pages PDF, 5 millions de caractères, 1 000 fichiers, 1 500 ateliers et 2 000 000 octets pour le flux complet.

Le dépôt public reçoit uniquement les ateliers, qui peuvent inclure des extraits, et le registre technique des empreintes et statuts. Le traitement par GitHub Actions utilise un espace éphémère. Pour retrouver le détail nominatif des erreurs, lancer dans une copie de travail privée, avec la variable MISSION_DRIVE_FOLDER déjà renseignée, la commande suivante et consulter report.json dans le dossier choisi. Ne jamais publier ce rapport.

```sh
python3 -m ops.drive_sync --inbox ../mission-import-prive
```

Le traitement vérifie les en-têtes de version puis le contenu si nécessaire. Un fournisseur peut tarder à signaler certaines modifications. Si le lot dépasse les limites du client ou si la collecte échoue, la dernière version publiée reste disponible. Vérifier périodiquement la planification, que GitHub peut suspendre après 60 jours d’inactivité du dépôt public.
