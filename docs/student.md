# Parcours élève E001 à E050

Depuis l’index Flutter, ouvrir E001 pour la visite, E004 pour créer un compte ou E021 pour étudier sans compte. E003, E004 et E006 utilisent le service de comptes à côté de l’API des leçons. Il faut HTTPS, sauf en boucle locale. Les cours embarqués, les exercices et les sujets d’entraînement restent accessibles hors connexion quand le client et les ressources nécessaires sont installés.

Le compte sert à s’identifier. Le jeton reste en mémoire. Le code de récupération s’affiche après inscription ou remplacement du mot de passe. Il faut le conserver séparément, car aucun SMS ni courriel ne sera envoyé. En l’absence de ce code, cette interface ne permet pas de récupérer un mot de passe oublié.

Les résultats, notes et réglages de ces écrans sont **locaux et non chiffrés**. La connexion au même compte réouvre ses données sur le même appareil et dans le même profil de navigateur. Les espaces sont séparés par identifiant opaque. Le stockage local reste lisible pour une personne ayant accès aux données de l’appareil. En mode invité, les progrès sont temporaires sauf activation explicite dans E013. Les préférences visuelles, la visite et les copies demandées sont conservées dans les deux modes. E013 permet d’effacer les données du profil élève courant. Cette opération ne supprime ni le compte serveur ni les données d’autres modules. Les préférences locales peuvent être perdues en cas de nettoyage du navigateur, d’écriture concurrente ou de limite de stockage. Éviter les données sensibles et les appareils partagés.

## Périmètre vérifiable

| Écran | Utilisation | Limite |
|---|---|---|
| E001 | Reprendre la visite, une session active ou les cours | Une nouvelle connexion est requise après redémarrage pour les comptes |
| E002 | Parcourir et quitter les trois cartes | Français uniquement |
| E003 | Ouvrir une session par pseudonyme et mot de passe | Aucun fournisseur Google, téléphone ou courriel |
| E004 | Créer un compte pseudonyme après confirmation du stockage local | Pas de contrôle d’identité ni de procédure d’autorisation parentale |
| E005 | Lire le code de récupération délivré après inscription ou rotation | Aucun code de validation SMS |
| E006 | Réinitialiser le mot de passe avec le code et recevoir son remplaçant | Exige le code précédent |
| E007 | Choisir l’année, l’examen et le statut | Les années sont proposées pour la préparation |
| E008 | Enregistrer la série, la LV2 et une option | Pas de contrôle d’éligibilité par lycée |
| E009 | Vérifier la cible sur 20 et produire des séances | Les créneaux proposés sont à 18 h |
| E010 | Reprendre ou passer le diagnostic, obtenir un résultat | Trois questions d’orientation sans valeur certificative |
| E011 | Reprendre une ressource, consulter le prochain créneau et le dernier quiz | Aucun décompte officiel ni moyenne scolaire |
| E012 | Changer le surnom et la série, se déconnecter | Le surnom local ne change pas le pseudonyme du compte. Aucune photo ou école recueillie |
| E013 | Régler le contraste et le thème, exporter les résultats, effacer l’espace élève local | Export par presse-papiers. Pas de fermeture du compte serveur |
| E014 | Marquer des entrées comme lues et ouvrir leur destination | Cartes locales de navigation, aucun service push |
| E015 | Programmer et déplacer une séance | Rappel dans l’agenda uniquement |
| E016 | Filtrer les essais par période, voir les réussites par matière et les scores des quiz | Pas d’agrégation entre appareils |
| E017 | Recalculer les séances futures sur une à quatre semaines | Répartition uniforme |
| E018 | Rechercher, ouvrir et retirer des favoris avec annulation | Pas de partage |
| E019 | Rouvrir une ressource récente et reprendre un bloc mémorisé | Cent destinations récentes au maximum |
| E020 | Lire ou supprimer la copie texte enregistrée | Une seule copie d’entraînement à la fois |
| E021 | Rechercher la matière et filtrer le catalogue embarqué par examen | L’annuaire donne des indications, sans téléchargement tiers. Les publications du serveur sont dans Mes leçons |
| E022 | Choisir et déplier une leçon | Catalogue embarqué, couverture officielle à vérifier |
| E023 | Reprendre un bloc, explorer le sommaire, les cartes et les laboratoires | Les blocs évalués sont regroupés dans E029 |
| E024 | Parcourir le storyboard et modifier la vitesse | Pas de flux vidéo |
| E025 | Faire défiler la transcription et reculer de dix secondes | Pas de piste sonore |
| E026 | Rechercher une page, zoomer et marquer une page | Texte paginé, sans moteur PDF |
| E027 | Déplier les éléments de synthèse et ouvrir les cartes | Aucun transfert automatique dans E081 |
| E028 | Créer, supprimer et rouvrir une note ancrée au bloc | Texte et formules brutes, aucune transmission |
| E029 | Valider les réponses, reprendre le quiz en cours | Comparaison textuelle stricte après normalisation de casse et des espaces externes |
| E030 | Reconstituer le score et consulter les explications | Score d’entraînement calculé sur le client |
| E031 | Chercher et paginer les QCM du catalogue, trois exercices de choix multiples et une rédaction | Durées indicatives, aucun sujet distant |
| E032 | Filtrer par discipline, durée et statut inédit | Filtres des QCM |
| E033 | Choisir une difficulté et lire des exemples | Difficulté indicative déterminée par l’examen et les points |
| E034 | Valider une réponse simple ou un ensemble exact | Aucun crédit partiel |
| E035 | Garder le brouillon et comparer à une résolution | Aucune copie envoyée ou notée |
| E036 | Déplier deux aides et revenir à la question | Entraînement libre uniquement |
| E037 | Voir le corrigé correspondant à la tentative et réessayer | Les anciennes versions restent consultables, leur relance exige la présence de la question |
| E038 | Ouvrir la correction d’un essai incorrect | Aucune classification automatique des difficultés |
| E039 | Gérer les exercices favoris | Aucune collection collaborative |
| E040 | Relire les essais, le temps et le recours aux indices | Le temps inclut les pauses |
| E041 | Rechercher une session d’entraînement | Les sessions et sujets sont fictifs |
| E042 | Choisir une année ou voir une session vide | Deux variantes locales |
| E043 | Parcourir les séries BAC | Même exercice transversal pour les séries |
| E044 | Filtrer les disciplines de la session | Mathématiques uniquement |
| E045 | Lire le sujet, lancer une composition ou ouvrir le corrigé | Aucun sujet officiel reproduit |
| E046 | Consulter les étapes du corrigé proposé | Corrigé pédagogique sans homologation |
| E047 | Voir les points de chaque sous-question | Barème local fixe |
| E048 | Conserver un paquet texte avec sujet et corrigé | Remplace la copie précédente |
| E049 | Reprendre le brouillon et rendre les deux réponses | Temps indicatif, sans surveillance |
| E050 | Comparer les scores et le temps des compositions | Résultats locaux hors classement |

## Vérification

Depuis le dossier mobile, exécuter `flutter test test/student_test.dart`. Les tests couvrent notamment le passage du laboratoire à la carte puis au quiz, le score, la relance de l’espace invité et le changement de compte. Les tests d’interface utilisent un transport HTTP de test pour l’authentification. La validation du serveur de comptes doit être exécutée séparément.
