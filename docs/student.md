# Parcours élève E001 à E050

Depuis l’index Flutter, ouvrir E001 pour la visite, E004 pour créer un compte ou E021 pour étudier sans compte. E003, E004 et E006 utilisent le service de comptes à côté de l’API des leçons. Il faut HTTPS, sauf en boucle locale. Les cours embarqués, les exercices et les sujets d’entraînement restent accessibles hors connexion quand le client et les ressources nécessaires sont installés.

Le compte sert à s’identifier. Le jeton reste en mémoire. Le code de récupération s’affiche après inscription ou remplacement du mot de passe. Il faut le conserver séparément, car aucun SMS ni courriel ne sera envoyé. En l’absence de ce code, cette interface ne permet pas de récupérer un mot de passe oublié.

Les résultats, notes et réglages de ces écrans sont **conservés par défaut sur cet appareil, sans chiffrement local**. La connexion au même compte réouvre ses données sur le même appareil et dans le même profil de navigateur. Les espaces sont séparés par identifiant opaque. Le stockage local reste lisible pour une personne ayant accès aux données de l’appareil. En mode invité, les progrès sont temporaires sauf activation explicite dans E013. Les préférences visuelles, la visite et les copies demandées sont conservées dans les deux modes. E013 permet d’effacer les données du profil élève courant. Cette opération ne supprime ni le compte serveur, ni sa sauvegarde distante, ni les données d’autres modules. Les préférences locales peuvent être perdues en cas de nettoyage du navigateur, d’écriture concurrente ou de limite de stockage. Éviter les données sensibles et les appareils partagés.

## Sauvegarde volontaire sur le serveur

Une fois connecté, ouvrir **E013 · Préférences**. Aucun progrès n’est transféré automatiquement. La sauvegarde ne constitue ni un relevé officiel ni une preuve de réussite.

1. **Sauvegarder mes progrès** présente les catégories transmises avant de demander l’accord. Le diagnostic, les repères de lecture, les scores de quiz, les exercices corrigés avec les choix et aides utilisés, les résultats numériques de composition, les dates et durées sont envoyés au serveur du compte. Le profil local, les notes, les recherches, les brouillons, les favoris, l’agenda et l’historique de navigation ne figurent pas dans le document. Le jeton de session reste dans l’en-tête d’authentification. La taille maximale de la requête est de 256 Kio.
2. **Restaurer mes progrès** lit la sauvegarde du compte et compare ses volumes à ceux de l’appareil. **Remplacer mes résultats** écrase ces catégories locales, sans fusion. Annuler conserve les progrès locaux. Un document incompatible ou une sauvegarde vide ne déclenche aucun remplacement.
3. **Supprimer la sauvegarde distante** demande une confirmation avant d’effacer les résultats du serveur. Les résultats de cet appareil restent disponibles. Le numéro de version distant est conservé pour refuser les mises à jour tardives.

L’API utilise GET et PUT sur `/api/progress`. Chaque envoi indique la version connue. Un conflit HTTP 409 signale une modification depuis un autre appareil. Conserver les résultats utiles localement avec **Copier mes résultats** avant de décider de restaurer la nouvelle version. Cet export synthétique par presse-papiers ne permet pas une réimportation complète. En cas de coupure pendant un envoi, consulter la sauvegarde avant de réessayer.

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
| E013 | Régler le contraste et le thème, sauvegarder et restaurer les résultats, gérer les copies locale et distante | Sauvegarde manuelle, sans fusion ni fermeture du compte serveur |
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
| E041 | Chercher, filtrer et actualiser les références par examen, série, année, matière, session et disponibilité du corrigé complet | Couverture limitée aux documents indexés. Le sélecteur Exercices locaux donne accès aux variantes fictives |
| E042 | Filtrer les références par année | Une année non documentée reste non précisée |
| E043 | Choisir une série exacte du BAC ou le BEPC | A, A1 et A2 restent indépendantes, de même que F et ses spécialités. Les séries sans document sont signalées |
| E044 | Filtrer les matières selon la session et la série choisies | Les disciplines affichées dépendent des références répertoriées |
| E045 | Vérifier le type de document, les avertissements, la source, la page et les références de correction, copier le lien | Ouvrir le lien dans un navigateur connecté. Seuls les exercices locaux permettent une composition et une correction dans l’application |
| E046 | Choisir un corrigé complet, un corrigé partiel ou un barème documenté et lire la note associée | Aucune solution inventée si la référence manque. Les exercices locaux disposent de leur propre résolution |
| E047 | Voir les points de chaque sous-question | Barème local fixe |
| E048 | Conserver un paquet texte avec sujet et corrigé | Remplace la copie précédente |
| E049 | Reprendre le brouillon et rendre les deux réponses | Temps indicatif, sans surveillance |
| E050 | Comparer les scores et le temps des compositions | Résultats locaux hors classement |

## Consulter les références d’épreuves

Dans E041, choisir **Documents sources**, puis BEPC ou BAC. Les séries A, A1, A2, B, C, D, E, F, F1, F2, F4 et GC2 ont des filtres séparés, avec une catégorie pour les documents dont la série reste inconnue. Chaque fiche reprend le type indiqué dans le catalogue initial `assets/epreuves.json`. **Actualiser les références** envoie une requête publique sans authentification à `GET /api/epreuves`. Une liste valide remplace l’index en mémoire pour la session. En cas d’échec, le dernier index utilisable reste affiché. Au redémarrage, le catalogue embarqué est de nouveau disponible. Un exemple de sujet ou un format d’épreuve n’atteste pas qu’une épreuve a été donnée lors d’une session nationale. Les sélections sans document sont signalées. Les résultats sont affichés par huit.

Les deux filtres sont indépendants et se cumulent avec la série, la matière et l’année. **Sujets de session** retient uniquement les documents classés `annale`. **Avec corrigé complet** exige au moins une référence de type `corrigé`. Un barème ou un corrigé partiel ne suffit pas. Activer les deux pour rechercher exclusivement les annales accompagnées d’un corrigé complet.

Ouvrir la fiche dans E045. Lire l’éventuel avertissement avant de consulter le document, même si aucun corrigé n’est disponible. Les indications sur la session permettent de vérifier l’identification d’une annale lorsqu’elles sont fournies. Choisir **Consulter les références de correction** pour accéder à E046. Si plusieurs références sont proposées, sélectionner celle souhaitée. La nature, le domaine, les pages, la note et le lien correspondent à la référence sélectionnée. En l’absence de source pour le corrigé ou le barème, une mention explicite remplace la solution.

Sur le Web, utiliser **Ouvrir le document source**. Sur mobile, copier le lien du sujet ou de la correction pour l’ouvrir dans un navigateur. Pour les fichiers Word, la pagination reste indicative et peut varier selon le logiciel. Pour les PDF, le repère `#page=N` demande au lecteur PDF d’afficher la page N. Si le lecteur ignore le repère, utiliser le numéro indiqué dans la fiche. L’index est embarqué, mais le contenu des documents reste chez les éditeurs. **Exercices locaux** ouvre un parcours d’entraînement distinct.

## Vérification

Depuis le dossier mobile, exécuter `flutter test test/student_test.dart test/student_sync_test.dart test/student_papers_test.dart`. Les tests couvrent notamment le passage du laboratoire à la carte puis au quiz, le score, la relance de l’espace invité et le changement de compte. Le parcours des épreuves est vérifié sur des données de test avec une alimentation distante simulée. Les tests d’interface utilisent un transport HTTP de test pour l’authentification et les sauvegardes, y compris les conflits de version, les confirmations et les suppressions. La validation du serveur de comptes doit être exécutée séparément.
