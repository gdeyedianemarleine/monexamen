# Espaces famille, enseignement et gestion

## Fonctionnement

Le studio communique avec le serveur Python de l’application sur `/api/lessons`. Le catalogue public, la sauvegarde distante, la soumission, le retour et la publication passent par ce serveur. Les autres opérations de gestion restent sur l’appareil. Les profils, les comptes de démonstration, les incidents et les valeurs d’exemple servent à tester les parcours. N’utilisez aucune donnée personnelle réelle.

Pour publier une leçon depuis Flutter, lancer le serveur avec deux clés distinctes, puis ouvrir E112. Créer une leçon locale ou utiliser une copie de travail. Dans E113, remplir les champs pédagogiques et ouvrir E114 pour insérer un quiz corrigé. Revenir au studio par son bouton. Tester le cours en mode élève, puis saisir la clé auteur dans le panneau serveur et soumettre. Dans E117 ou E135, saisir la clé de relecture, vérifier la version puis publier ou renvoyer avec un motif. Actualiser la bibliothèque pour voir les publications.

Les clés saisies sont conservées seulement dans le panneau ouvert. Déconnecter le panneau après utilisation, notamment sur un appareil partagé. Les clés sont envoyées dans l’en-tête Authorization à l’API configurée en HTTPS ou sur la boucle locale. Le serveur impose les droits et la révision. Une clé de rôle partagée ne vérifie pas l’identité individuelle du relecteur. En cas de conflit, E112 permet de récupérer une nouvelle copie de la version courante sans remplacer le travail local. En cas de coupure après un envoi, vérifier la liste avant de recommencer.

Les préférences de l’appareil contiennent des données non chiffrées dans `mission.community.v1` et une sauvegarde facultative dans `mission.community.v1.backup`. Elles sont communes aux utilisateurs du profil système ou du navigateur. Le stockage est adapté à une maquette de gestion locale avec des données fictives. Il ne garantit ni confidentialité, ni écritures simultanées entre appareils, ni conservation après effacement des données. Une erreur de stockage est signalée à l’écran. Les exports locaux utilisent le presse-papiers.

## Couverture des interfaces

| Écran | Fonction disponible et limite |
| --- | --- |
| E101 | Bascule entre deux profils de démonstration. Les mesures sont des exemples. |
| E102 | Contrôle local du code à usage unique, échéance et retrait. Aucune invitation externe. |
| E103 | Périodes et résultats d’exemple soumis aux restrictions familiales locales. |
| E104 | Rapport familial filtré et copie texte ou CSV selon les autorisations. |
| E105 | Seuil et délai d’acquittement mémorisés. Aucune notification système. |
| E106 | Proposition d’objectif, réponse fictive, planning local conservé en cas de refus. |
| E107 | Place familiale affectable et libérable localement. Aucun achat réel. |
| E108 | Portée temporelle et révocation de l’accès aux rapports sur cet appareil. Consentement simulé. |
| E109 | Sélection des données partagées et copie de l’export filtré. |
| E110 | Préférences et fermeture de la session parent de démonstration. |
| E111 | Compteurs locaux des ressources et copies, accès aux outils et au lecteur. |
| E112 | Catalogue authentifié du serveur, import de la dernière version modifiable, création, duplication et archivage locaux. |
| E113 | Édition, ordre des blocs, simulation scientifique, test dans le lecteur, sauvegarde et soumission au serveur. LaTeX sous forme de texte. |
| E114 | QCM et réponse courte avec test, barème et correction, insertion dans le cours actif. |
| E115 | Composition locale sans doublon, aperçu puis insertion en activité textuelle. |
| E116 | Référence textuelle avec licence et description. Aucun fichier transféré. |
| E117 | File réelle de relecture, aperçu, comparaison des versions et décision authentifiée avec confirmation. |
| E118 | Notes et contrôle de barème sur copies fictives. Aucun retour réseau. |
| E119 | Taux calculé sur des effectifs d’exemple, lien vers l’éditeur. |
| E120 | Saisie de qualification et vérification fictive. Aucun justificatif envoyé ni conservé sur disque. |
| E121 | Effectifs, classes et licences du périmètre local école et année. Résultats sur exemples. |
| E122 | Création de classe, unicité du code par école et année, archivage. |
| E123 | Inscription et transfert locaux avec historique de classe. |
| E124 | Statut local d’invitation et de suspension. Aucun courriel ni contrôle d’accès distant. |
| E125 | Planification locale et blocage des nouveaux départs après annulation. Notifications simulées. |
| E126 | Notes d’exemple distinctes des absences et filtre des copies. |
| E127 | Rapport de classe filtré, copie texte ou CSV. |
| E128 | Prévalidation et insertion de lignes CSV simples sans doublons. Aucun import XLSX. |
| E129 | Affectation et libération de deux licences locales, sans transaction multiutilisateur. |
| E130 | Paramètres par école, aperçu et enregistrement local du nom. |
| E131 | Compteurs calculés sur les files locales de tickets et signalements. |
| E132 | Recherche, suspension motivée et réactivation de comptes fictifs avec journal. |
| E133 | Copie de rôles locaux. Les modèles système sont protégés. |
| E134 | Matrice locale et contrôle du périmètre. Aucun effet sur les rôles du serveur. |
| E135 | Publication publique immédiate après relecture sur le serveur. Pas de programmation différée ni de dépublication via cette API. |
| E136 | Décision et niveau d’urgence sur signalement fictif. |
| E137 | Contrôle du cumul des demandes sur une transaction fictive. Aucun remboursement exécuté. |
| E138 | Journal local d’exemple et contrepassation avec référence, sans mouvement financier. |
| E139 | Audience selon le consentement local, préparation et annulation. Aucun envoi. |
| E140 | Affectation, réponse, note interne et réouverture d’un ticket d’exemple. |
| E141 | Activité réelle du journal local filtrée par territoire et période. Aucun agrégat national. |
| E142 | Création et activation locales de territoires avec contrôle des codes. |
| E143 | Versions locales du référentiel avec session de démonstration attachée à sa version initiale. |
| E144 | Séries et archivage locaux conservant les anciens libellés. |
| E145 | Simulation de pondérations et demandes locales avec contrôles du coefficient et des doublons. |
| E146 | Compteur simulé avec budget et quota, sans fournisseur IA distant. |
| E147 | Recherche, filtrage temporel et copie du journal local. Les 500 derniers événements sont sauvegardés. |
| E148 | Révocation locale de la session parent. Second facteur simulé. |
| E149 | Instantané réel des préférences locales de gestion avec durée de validité et test de restauration dans un objet isolé. Pas de sauvegarde de la base serveur. |
| E150 | Mesure manuelle de disponibilité et latence de l’API publique, historique des 20 derniers contrôles et acquittement. Aucune télémétrie serveur privilégiée. |

## Vérification

Depuis `mobile`, exécuter `flutter test test/community_api_test.dart test/community_test.dart`. Le premier fichier démarre le serveur Python sur la boucle locale avec une base temporaire et des clés éphémères. Le second vérifie les règles locales sur des widgets. Les tests de rendu de `screens_test.dart` couvrent aussi les 50 pages de ce module.
