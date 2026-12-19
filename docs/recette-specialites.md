# Recette publique des spécialités · 0.10.0+11

Instantané avant extension, en lecture seule et sans compte. Le fichier Web `/app/main.dart.js` de monexamen.vercel.app a la même empreinte SHA-256 que la [recette locale des 150 parcours](qa-campus.md). L’API publique fournit 541 leçons. Les chiffres suivants concernent les documents, indépendamment des leçons.

| Vérification | Constat |
| --- | --- |
| Index des références | 184 documents, 3 514 pages. Index identique à la ressource Flutter. |
| Documents de classe | 112 identifiants distincts, 6 184 pages. Les 112 fiches respectent les contraintes du lecteur. |
| Répartition | 43 fiches en troisième et 69 en terminale. Seules A, A1, A2, C, D et E ont des fiches. |
| Pages JPEG | Les 6 184 fichiers locaux existent, commencent par la signature JPEG et font moins de 10 Mio. En ligne, deux sondages réussis sans redirection, première page du premier document et dernière page du dernier. |

Pour compléter les spécialités, publier les pages avant l’index public `/documents/classes.json` (4 Mio maximum). Renseigner les séries exactes du lecteur, par exemple F et F1 séparément. Vérifier ensuite les filtres et le zoom avec les [tests de bibliothèque](../mobile/test/class_documents_test.dart) et [du lecteur](../mobile/test/document_reader_test.dart), puis ouvrir les nouvelles pages en ligne. Le contrôle des signatures JPEG ne garantit ni la lisibilité ni la correspondance pédagogique.

## Avant ouverture commerciale ou nationale

- Faire confirmer les droits de diffusion, la protection des données des mineurs et les validations pédagogiques par série. Le nombre de parcours testés ne démontre pas une couverture du programme.
- Confirmer l’offre d’hébergement commerciale et la qualification marchande. La [recette de paiement](billing.md) utilise un prestataire simulé. Vérifier les notifications et les droits attribués en environnement isolé avant toute vente.
- Produire les [rapports sur téléphones physiques et signatures de distribution](appareils.md). Documenter aussi les essais de charge, la restauration des sauvegardes et les limites distribuées décrites dans la [procédure d’exploitation](vercel.md).

Aucun contrôle des paramètres privés, paiement, test de charge ni changement en production pendant cette vérification.
