# Assistance aux élèves

L’élève utilise sa session habituelle pour créer, consulter et supprimer ses demandes. L’équipe d’assistance consulte la file et répond une seule fois par ticket. L’élève voit la réponse en actualisant la liste. Le service ne transmet ni courriel ni notification externe.

## Contrat HTTP

Envoyer un objet JSON à `POST /api/support` avec `Content-Type: application/json` et `Authorization: Bearer <jeton>`. Le corps est limité à 32 Kio. Le serveur vérifie la session élève pour les trois premières actions et la clé configurée via `MISSION_SUPPORT` en mode connecté contrôlé (rôle relecteur en recette locale) pour les deux dernières. Un champ de rôle ou d’identité fourni par le client est rejeté.

| Action | Champs supplémentaires | Réponse HTTP 200 |
| --- | --- | --- |
| `list` | Aucun | `{"tickets":[…],"more":false}`, du plus récemment modifié au plus ancien |
| `create` | `subject`, `message` | `{"ticket":{…}}` avec le statut `open` |
| `delete` | `id` | `{"deleted":true}` pour le propriétaire, même après clôture |
| `queue` | `offset` facultatif, entier positif ou nul | `{"tickets":[…],"more":true}` si une suite existe. 50 par page, ouverts d’abord, puis par ordre de création |
| `reply` | `id`, `reply` | `{"ticket":{…}}` avec le statut `closed` |

Les tickets ont les champs `id` (32 chiffres hexadécimaux minuscules), `subject`, `message`, `status`, `reply`, `createdAt` et `updatedAt`. Les dates sont en UTC au format ISO 8601. La réponse est une chaîne vide tant que la demande reste ouverte. Une réponse change l’ordre de la file. Actualiser à partir de la première page après traitement.

Le sujet tient sur une ligne de 1 à 100 caractères. Le message et la réponse comportent chacun de 1 à 2 000 caractères. Afficher les textes comme texte brut. Au maximum cinq demandes ouvertes et cinquante conservées par compte. Une fois la limite atteinte, l’élève peut supprimer une ancienne demande. En cas de coupure pendant un envoi, actualiser avant de renvoyer pour éviter les doublons.

Les erreurs 400 et 422 signalent une action, des champs ou des valeurs incorrects. Les codes 401 et 403 indiquent un défaut d’authentification ou de droits. Une suppression visant un ticket absent ou appartenant à un autre élève renvoie la même erreur 404. Une réponse concurrente déjà enregistrée ou une limite atteinte produit une erreur 409.

## Conservation et confidentialité

Les tickets persistent dans la base du service. La file masque les identifiants de compte et les pseudonymes. Le texte libre reste lisible par les agents habilités. Ne jamais inclure de coordonnées privées, mots de passe, codes de récupération ou clés. La détection de jetons collés par inadvertance ne suffit pas à anonymiser du texte libre.

La suppression enlève le ticket et sa réponse de la base active. La suppression de la ligne du compte efface également ses tickets. La déconnexion laisse l’historique intact. Aucun effacement automatique selon l’âge du ticket n’est configuré. Protéger la base et limiter séparément la rétention des sauvegardes, qui peuvent encore contenir des copies.

## Vérification

Lancer `python -m unittest -v test_support_api` depuis la racine. Les tests utilisent des bases temporaires, deux comptes distincts, des connexions concurrentes et un serveur local. Le test HTTP vérifie notamment le refus de la clé auteur et la visibilité de la réponse après clôture.
