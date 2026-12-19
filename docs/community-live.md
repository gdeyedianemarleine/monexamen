# Famille, classes et administration dans Flutter

La compilation avec `--dart-define=MISSION_LIVE=true` ouvre quatre entrées sur l’accueil. Les écrans de partage consultent `POST /api/community`. Les appels utilisent le même serveur que la bibliothèque, configuré par `MISSION_API`. Le client exige HTTPS hors boucle locale. Les parcours de démonstration de `docs/community.md` restent disponibles dans la compilation sans le drapeau live.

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
| E104 | Rapport CSV des enfants associés, avec vérification des droits et des compteurs avant copie |
| E105 | Alertes de réussite selon un seuil réglable et acquittement en mémoire dans l’espace ouvert |
| E106 | Objectif de tentatives proposé par le parent et accepté ou refusé par l’élève |
| E107 | Nombre d’enfants associés et accès au pass individuel du titulaire |
| E108 | Références des liens, retrait, confidentialité et assistance |
| E109 | Périmètre du bilan partagé et gestion des retraits |
| E110 | Profil, données et suppression du compte |
| E013 et E016 | Sauvegarde des progrès et résultats personnels depuis l’accueil |

Le bilan comprend le nombre de tentatives, les bonnes réponses, les bilans de quiz et les simulations enregistrées dans la sauvegarde du serveur. Le pourcentage correspond aux bonnes réponses divisées par les tentatives. L’interface évite ce calcul si aucune tentative ne figure dans la sauvegarde. Les notes personnelles et le contenu des réponses ne sont pas partagés. L’élève doit mettre à jour sa sauvegarde pour rendre ses nouveaux résultats visibles. Un bilan vide peut donc simplement indiquer une absence de sauvegarde. Utilisez le bouton **Actualiser** pour relire les données après un changement externe.

E101 à E110 affichent les derniers compteurs sauvegardés. Ils ne proposent ni segmentation par matière ou période ni programmation de notifications externes. Les alertes sont recalculées dans l’interface. Le partage se retire par lien et porte sur les quatre compteurs. Un objectif par lien fixe de 1 à 100 tentatives au total, sans échéance ni changement automatique du planning. Les deux personnes peuvent le supprimer. Une révocation du lien supprime aussi l’objectif. Le pass individuel ne couvre aucun autre compte.

## Enseignement et copies

1. Le responsable ouvre **Enseignement** ou invite un enseignant depuis E124. Les membres de l’équipe pédagogique choisissent une classe dans **Devoir** puis **Créer · Devoir**. Ils saisissent un titre unique, un énoncé et un délai entier de 0 à 366 jours. La valeur zéro laisse les remises ouvertes. La prévisualisation précède la confirmation.
2. L’élève ouvre **Établissements → Travaux de classe → Consulter → Rendre ma copie**. La remise est définitive et unique. L’heure du serveur détermine si le dépôt reste possible. Une clôture bloque les nouvelles remises.
3. L’enseignant ouvre **Correction**, choisit la classe et le travail, puis saisit une note entière sur 20 et un commentaire. Une seule correction par copie est acceptée. L’élève retrouve sa réponse et son retour dans **Notes**. Il ne reçoit aucun détail ni compteur de ses camarades.
4. Seuls le responsable et l’auteur peuvent clôturer ou supprimer le travail. Une suppression retire les copies et corrections. Un départ volontaire ou une exclusion efface les publications de ce membre avec leurs copies, ses propres remises et ses corrections. Un départ d’enseignant peut donc retirer des travaux et des notes déjà consultés.

| Écran | Portée réelle |
| --- | --- |
| E111 | Remises et corrections par classe sélectionnée |
| E112 | Consultation et duplication des leçons de classe, suppression selon droits |
| E113 à E116 | Création de leçons, exercices, devoirs et références textuels avec prévisualisation. Limite de 60 activités par classe et 1 500 caractères par texte. Aucun fichier téléversé ni notation automatique |
| E117 | File éditoriale distincte via `/api/lessons` avec clé de relecture, examen des données JSON, approbation ou retour. Les publications internes de classe ne rejoignent pas cette file |
| E118 | Correction humaine. Le pseudonyme est masqué dans cette vue, mais le texte libre et les autres écrans autorisés permettent une identification |
| E119 | Suivi des remises et taux de correction par travail, sans analyse des distracteurs |
| E120 | Rôles attribués par classe, sans certification des diplômes |

Les textes internes aux classes ne remplacent pas le catalogue interactif et ne déclenchent aucune diffusion nationale. Une approbation éditoriale sur E117 reste soumise aux conditions de mise en ligne du catalogue. Le rôle de classe ne confère aucune clé de relecture.

## Classes

| Écran | Fonction |
| --- | --- |
| E121 | Classes, rôle et référence. Départ volontaire ou suppression par le responsable |
| E122 | Création d’une classe ou adhésion par code à usage unique |
| E123 | Effectif, invitations élèves et retraits par le responsable |
| E124 | Équipe enseignante, invitations et retraits par le responsable |
| E125 | Consultation de toutes les publications de la classe, dépôt et suivi des remises |
| E126 | Consultation des notes et commentaires par travail et par copie, sans gestion des absences |
| E127 | Bilans individuels et copie CSV par classe pour le responsable et les enseignants |
| E128 | Comparaison locale de la première colonne d’un CSV simple séparé par des points-virgules avec les pseudonymes inscrits. Aucune inscription en masse ni prise en charge XLSX |
| E129 | Places disponibles et lien vers le pass individuel. Aucune licence collective |
| E130 | Modification du nom de la classe et de l’établissement par le responsable. Pas de logo ni de fiche institutionnelle vérifiée |

Le créateur saisit l’établissement et la classe, avec au plus 80 caractères par champ. Il devient responsable. Il génère un code par personne, en choisissant le rôle de destination. Le code élève commence par S et le code enseignant par T. Chaque rôle dispose d’un code actif par classe. Un nouveau code du même rôle invalide le précédent. Seul un code consommé crée une adhésion. Le titulaire voit son rôle et les conditions de partage avant confirmation.

Le responsable et les enseignants peuvent consulter les pseudonymes et les compteurs des élèves. Un élève voit uniquement sa propre adhésion et peut consulter ses résultats personnels. Un enseignant ne peut ni créer une invitation pour cette classe ni en exclure un membre. Le responsable doit supprimer la classe pour la quitter. La suppression retire les adhésions, les invitations, les publications, les copies et les corrections, sans effacer les comptes.

Les noms des établissements et les rôles attribués par invitation sont déclaratifs. L’application ne certifie ni un lien de parenté ni le statut officiel d’un établissement ou d’un enseignant. Vérifiez le destinataire avant de transmettre une invitation, particulièrement pour un accès enseignant.

## Administration

En déploiement contrôlé live, une clé de service distincte `MISSION_ADMIN` doit être configurée côté serveur. Ne la placez jamais dans une variable de compilation Flutter. L’interface utilise une requête séparée avec la clé en en-tête d’autorisation. Elle ne réutilise pas la session personnelle et ne sauvegarde ni clé ni bilan dans les préférences locales. Le verrou, la fermeture de l’écran ou le passage de l’application à l’état masqué ou suspendu effacent la clé détenue par cet écran.

| Écran | Fonction |
| --- | --- |
| E131 | Comptes, sessions non expirées, liens, classes, adhésions, codes actifs et volumes d’activités, copies et corrections |
| E136 | Recherche dans la page courante, navigation par lots de 50, révocation d’un lien ou suppression d’une classe après confirmation |
| E147 | 100 dernières opérations, avec recherche par référence et filtre par type |

Les actions administratives ne révèlent ni les pseudonymes ni les résultats individuels. L’audit affiche l’opération, sa date UTC et sa cible. Une clé partagée ne permet pas d’attribuer individuellement une action à un agent. Après une coupure, actualisez avant toute nouvelle tentative de modification. Les écrans ouverts sur d’autres appareils conservent leur dernier affichage jusqu’au prochain chargement.

## Vérification

Dans `mobile`, exécutez `flutter test --dart-define=MISSION_LIVE=true test/community_live_test.dart`. Les tests de widgets utilisent des réponses HTTP simulées pour isoler la navigation, le consentement, le contrôle des rôles et les opérations de modération. Les tests serveur sont distincts dans `test_community_api.py`.
