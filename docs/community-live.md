# Famille, classes et administration dans Flutter

La compilation avec `--dart-define=MISSION_LIVE=true` ouvre trois entrées sur l’accueil. Les écrans de partage consultent `POST /api/community`. Les appels utilisent le même serveur que la bibliothèque, configuré par `MISSION_API`. Le client exige HTTPS hors boucle locale. Les parcours de démonstration de `docs/community.md` restent disponibles dans la compilation sans le drapeau live.

## Suivi familial

1. L’élève se connecte avec son compte. Dans **Famille → Associer → Inviter un parent**, il lit les données partagées et confirme.
2. L’élève communique en privé le code de 16 caractères commençant par P. Il peut annuler un code encore inutilisé. Le nouveau code remplace le précédent et expire après dix minutes. La copie dans le presse-papiers reste facultative.
3. Sur son propre compte, le parent saisit le code dans **Associer** et confirme. Les résultats apparaissent dans **Résultats**.
4. L’un ou l’autre peut retirer le lien dans **Accès**. Une nouvelle invitation sera nécessaire pour le recréer. L’assistance peut recevoir la référence du lien en cas de signalement. Gardez le code d’invitation confidentiel.

| Écran | Fonction |
| --- | --- |
| E101 | Comptes associés, accès au partage et aux sauvegardes |
| E102 | Création, annulation ou utilisation du code |
| E103 | Bilan par enfant |
| E108 | Références des liens, retrait, confidentialité et assistance |
| E013 et E016 | Sauvegarde des progrès et résultats personnels depuis l’accueil |

Le bilan comprend le nombre de tentatives, les bonnes réponses, les bilans de quiz et les simulations enregistrées dans la sauvegarde du serveur. Le pourcentage correspond aux bonnes réponses divisées par les tentatives. L’interface évite ce calcul si aucune tentative ne figure dans la sauvegarde. Les notes personnelles et le contenu des réponses ne sont pas partagés. L’élève doit mettre à jour sa sauvegarde pour rendre ses nouveaux résultats visibles. Un bilan vide peut donc simplement indiquer une absence de sauvegarde. Utilisez le bouton **Actualiser** pour relire les données après un changement externe.

## Classes

| Écran | Fonction |
| --- | --- |
| E121 | Classes, rôle et référence. Départ volontaire ou suppression par le responsable |
| E122 | Création d’une classe ou adhésion par code à usage unique |
| E123 | Effectif, invitations élèves et retraits par le responsable |
| E124 | Équipe enseignante, invitations et retraits par le responsable |
| E127 | Bilans des élèves visibles individuellement par le responsable et les enseignants |

Le créateur saisit l’établissement et la classe, avec au plus 80 caractères par champ. Il devient responsable. Il génère un code par personne, en choisissant le rôle de destination. Le code élève commence par S et le code enseignant par T. Chaque rôle dispose d’un code actif par classe. Un nouveau code du même rôle invalide le précédent. Seul un code consommé crée une adhésion. Le titulaire voit son rôle et les conditions de partage avant confirmation.

Le responsable et les enseignants peuvent consulter les pseudonymes et les compteurs des élèves. Un élève voit uniquement sa propre adhésion et peut consulter ses résultats personnels. Un enseignant ne peut ni créer une invitation pour cette classe ni en exclure un membre. Le responsable doit supprimer la classe pour la quitter. La suppression retire les adhésions et les invitations, sans effacer les comptes.

Les noms des établissements et les rôles attribués par invitation sont déclaratifs. L’application ne certifie ni un lien de parenté ni le statut officiel d’un établissement ou d’un enseignant. Vérifiez le destinataire avant de transmettre une invitation, particulièrement pour un accès enseignant.

## Administration

En déploiement contrôlé live, une clé de service distincte `MISSION_ADMIN` doit être configurée côté serveur. Ne la placez jamais dans une variable de compilation Flutter. L’interface utilise une requête séparée avec la clé en en-tête d’autorisation. Elle ne réutilise pas la session personnelle et ne sauvegarde ni clé ni bilan dans les préférences locales. Le verrou, la fermeture de l’écran ou le passage de l’application à l’état masqué ou suspendu effacent la clé détenue par cet écran.

| Écran | Fonction |
| --- | --- |
| E131 | Comptes, sessions non expirées, liens et classes |
| E136 | Recherche dans la page courante, navigation par lots de 50, révocation d’un lien ou suppression d’une classe après confirmation |
| E147 | 100 dernières opérations, avec recherche par référence et filtre par type |

Les actions administratives ne révèlent ni les pseudonymes ni les résultats individuels. L’audit affiche l’opération, sa date UTC et sa cible. Une clé partagée ne permet pas d’attribuer individuellement une action à un agent. Après une coupure, actualisez avant toute nouvelle tentative de modification. Les écrans ouverts sur d’autres appareils conservent leur dernier affichage jusqu’au prochain chargement.

## Vérification

Dans `mobile`, exécutez `flutter test --dart-define=MISSION_LIVE=true test/community_live_test.dart`. Les tests de widgets utilisent des réponses HTTP simulées pour isoler la navigation, le consentement, le contrôle des rôles et les opérations de modération. Les tests serveur sont distincts dans `test_community_api.py`.
