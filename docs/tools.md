# Parcours E051 à E100

## Version connectée du campus

Les écrans E051 à E080 reçoivent les versions publiées des cours déjà filtrées par examen, série et droit d’accès. La liste se met à jour au chargement du catalogue du campus. Un catalogue vide reste vide. Le changement de compte réinitialise l’espace de travail. Les conversations et copies d’entraînement sont conservées uniquement en mémoire, séparées du catalogue pilote. La fermeture, le remplacement du catalogue ou le changement de parcours peut les faire disparaître.

| Écrans | Parcours connecté et limites |
|---|---|
| E051–053 | Le guide classe les extraits locaux selon les mots-clés et l’intention. La spécialité dépend des disciplines publiées. La relance « un exemple » ou « encore un indice » cherche un autre passage du même cours. Aucune génération de réponse. |
| E054–057 | Photo, recadrage, relecture et import de texte sur le Web. Reconnaissance de texte selon le navigateur, ou transcription manuelle. Dictée Web facultative. Les conditions propres à la dictée sont indiquées plus bas. |
| E058–060 | Historique en mémoire, citations des blocs d’origine et choix de la démarche. Les extraits donnent accès aux exercices de la leçon. Le laboratoire 3D est proposé pour les modèles compatibles. |
| E061–064 | Choix d’une matière, jusqu’à 15 questions issues des cours, créneau personnel en heure d’Abidjan et acceptation des consignes. Le créneau ne déclenche aucun rappel. |
| E065–069 | Épreuve de 15 minutes sur l’horloge de l’appareil. La remise fige les réponses. Chaque réponse juste rapporte la même fraction de 20. E068 permet de reprendre les seules erreurs en mode exercices et d’enregistrer explicitement la note sur le compte. E061 affiche les dernières notes du parcours et les corrigés de la session. Aucune transmission des copies et aucune certification. |
| E070 | L’élève voit le sujet et le message exacts avant de demander au support de vérifier une question. Seule l’action d’envoi crée un ticket via `POST /api/support`. Les réponses de l’élève ne sont pas jointes. Les suites se consultent dans E100. |
| E071–074 | Records personnels ex æquo, moyennes par discipline, activité et parcours. Le dernier écran compare les seuls parcours du compte. Aucun classement national, régional ou scolaire disponible. |
| E075 | Choisir une matière pour une partie de Mission Orion ou des Duos. Les Duos utilisent de deux à quatre cartes de cours dont les questions et réponses sont uniques dans la sélection. Seules les associations justes au premier essai rapportent un point. Un score de 80 % ou plus valide un défi. Le bilan de jeu passe par `study.record` comme les autres exercices. |
| E076–080 | Badges, trophées, niveaux, statistiques par matière et titre personnel calculés sur les résultats Jeux du parcours courant. Chaque jeu rapporte son pourcentage entier de réussite en XP. Un niveau vaut 300 XP. Les étoiles dépensées pour des indices ne modifient pas ce calcul. |

Sur E068, « Enregistrer ma note » envoie à `POST /api/study` le type `Examens blancs`, la matière, le nombre de réponses justes et le nombre total de questions. La copie et les erreurs détaillées ne sont pas incluses. Une sauvegarde échouée ou sans confirmation ne déclenche aucune nouvelle tentative automatique. En cas de perte de la réponse réseau, vérifier l’historique avant de réessayer pour éviter un doublon. Le créneau et la copie en cours ne sont pas restaurés après fermeture du campus.

Le service de profil renvoie au maximum les 200 derniers résultats du compte, toutes activités confondues. Moyennes et distinctions sont recalculées sur cette fenêtre et peuvent évoluer lorsqu’un ancien résultat en sort. Ces scores sont déclarés par le lecteur et ne constituent pas des résultats officiels. Le bouton d’actualisation relit le profil. Aucune autre identité d’élève n’est affichée.

Depuis `mobile`, lancer `flutter test test/activities_live_test.dart test/practice_test.dart`. Les tests parcourent les trente écrans sur une largeur de 320 pixels, contrôlent l’origine des extraits, la correction, les récompenses et l’envoi explicite au support avec un transport HTTP simulé.

## Catalogue pilote et parcours locaux hors campus

Le lecteur utilise le catalogue embarqué au moment de la compilation. Une publication ultérieure du studio ne rafraîchit pas encore cet index. L’assistant extrait les passages des cours disponibles. Ses réponses ne sont pas générées. La recherche s’effectue sur l’appareil et tolère les accents et certains pluriels. Elle classe les documents selon les termes communs au titre, à la compétence et aux passages, puis privilégie les blocs correspondant au mode demandé.

La copie d’examen, le cahier et les transactions de test sont enregistrés dans les préférences de l’appareil sous une clé propre au compte. Le mode invité partage un espace invité sur cet appareil. Le dialogue et les défis restent en mémoire jusqu’au changement de profil ou à la fermeture. Les demandes d’assistance envoyées sont conservées sur le serveur. Les préférences locales ne sont pas un coffre-fort chiffré. N’y déposer aucune information sensible.

## Guide de révision

| Écran | Fonction disponible et limite |
|---|---|
| E051 | Parcourir les titres du niveau et de la matière sélectionnés, sans quota. |
| E052 | Poser une question par mots-clés, choisir la démarche, interrompre la lecture progressive et signaler localement. |
| E053 | Sélectionner parmi les 13 disciplines, BEPC ou BAC et trois intentions de recherche. |
| E054 | Choisir une photo sur le Web ou recopier un énoncé. |
| E055 | Vérifier le recadrage et corriger la transcription avant de confirmer les termes. |
| E056 | Importer un fichier .txt sur le Web ou coller du texte brut et retenir les paragraphes utiles, jusqu’à vingt. Pas de lecteur PDF dans cet écran. |
| E057 | Dicter en français dans un navigateur compatible, arrêter, corriger et confirmer. La saisie manuelle reste toujours disponible. |
| E058 | Rechercher, renommer, supprimer ou reprendre un fil pendant la session. |
| E059 | Consulter jusqu’à trois passages de la dernière question avec titre, niveau, bloc, source et contexte. Une recherche infructueuse ne crée aucune citation. |
| E060 | Régler le mode de réponse et l’historique des nouveaux fils. Français uniquement. |

### Fichiers locaux sur le Web

Dans E054 ou E055, choisir une image JPEG, PNG ou WebP de 8 Mio au plus. Le navigateur crée un aperçu en mémoire de 1 600 pixels maximum sur le plus grand côté. Tourner la photo avant d’ajuster les curseurs de largeur et de hauteur, car une rotation rétablit le cadre entier. Retirer les noms et coordonnées. La commande **Retirer la photo** libère le brouillon d’image sans effacer le texte recopié.

La commande **Lire le texte avec le navigateur** apparaît uniquement si le navigateur expose `TextDetector` en contexte sécurisé. L’application soumet au détecteur natif le seul cadrage affiché. Le texte reconnu doit être relu et accepté avant de remplacer le formulaire. Si cette API est absente ou échoue, recopier le passage au clavier. Aucun service distant de reconnaissance n’est configuré dans l’application.

Dans E056, choisir un fichier `.txt` en UTF-8 de 64 Kio au plus. Vérifier son contenu, appuyer sur **Utiliser ce texte**, puis choisir les paragraphes utiles. Ces commandes ne téléversent aucun fichier. La recherche se déroule sur l’appareil. Hors Web, le clavier et le collage restent possibles.

Depuis `mobile`, lancer `python3 test/media_import_browser.py` avec Chromium et Playwright pour tester la sélection de fichiers, la rotation, le recadrage et les rejets. Le test simule uniquement le détecteur de texte, sans évaluer sa précision sur des énoncés réels.

### Dictée facultative sur le Web

Ouvrir E057 en HTTPS ou sur localhost. Vérifier le texte de consentement et cocher la case pour cette dictée, puis appuyer sur **Dicter en français**. Selon le navigateur, le service de reconnaissance peut traiter la voix sur les serveurs de son fournisseur. Ne pas dicter de données personnelles. Refuser l’autorisation ou laisser la case décochée permet de travailler au clavier.

Le lecteur utilise `SpeechRecognition` ou `webkitSpeechRecognition`. Il ne conserve aucun fichier audio. La transcription provisoire apparaît dans le champ. L’arrêt fige le texte reçu, coupe la reconnaissance et impose de redonner son accord avant de recommencer. L’écoute cesse également après une minute, quand la page est masquée ou quand on quitte cet écran. Le texte corrigé est transféré au champ de question d’E052 seulement après confirmation. La recherche nécessite une deuxième action dans le guide.

La dictée est désactivée hors Web et lorsque le navigateur ou le contexte ne prend pas en charge cette API. Le service vocal peut aussi être indisponible malgré la présence de l’API. Les tests automatisés couvrent le formulaire et les événements du navigateur avec des données synthétiques. La qualité de transcription d’une voix réelle dépend du navigateur, de ses autorisations et du microphone.

Depuis `mobile`, lancer `flutter test test/speech_test.dart` pour le formulaire et `python test/speech_browser.py` pour le pont JavaScript avec Dart, Playwright et Chromium.

## Entraînement local

L’heure et les réponses dépendent de l’appareil. Le corrigé est inclus dans les données locales. Ces sessions ne conviennent pas à la certification ou à la compétition officielle.

| Écran | Fonction disponible et limite |
|---|---|
| E061 | Constituer une épreuve à partir des questions des cours d’une discipline et d’un niveau ou choisir cinq calculs numériques. |
| E062 | Planifier un créneau local en heure d’Abidjan, détecter un chevauchement et annuler. Pas de notification système. |
| E063 | Accepter les conditions et retrouver la convocation locale. |
| E064 | Vérifier le stockage, accepter le règlement et lancer les quinze minutes. |
| E065 | Saisir les réponses, poser des drapeaux et reprendre la copie avec son échéance. |
| E066 | Inspecter les questions et revenir à un numéro. |
| E067 | Vérifier les blancs, confirmer la remise et figer la copie. |
| E068 | Lire le résultat sur vingt et le reçu local. Chaque question a le même poids dans cette épreuve. |
| E069 | Comparer chaque réponse au corrigé et consulter le critère. |
| E070 | Rédiger une demande de réexamen attachée à la copie, conservée localement sans transmission. |

## Résultats personnels et défis

Les quatre vues de classement montrent les tentatives du profil courant avec sélection du sujet et rang ex æquo. Les services de gestion et de vérification de cohortes ne sont pas connectés. Aucun score fictif ou privé d’un autre compte n’est affiché.

| Écran | Fonction disponible et limite |
|---|---|
| E071 | Classer les essais personnels, retrouver la dernière copie et paginer. Aucun classement national publié. |
| E072 | Revoir les réponses personnelles. Données régionales indisponibles. |
| E073 | Inspecter les copies personnelles. Aucun accès à une classe privée. |
| E074 | Filtrer par sujet disponible. Comparaison entre séries indisponible. |
| E075 | Réussir trois calculs en deux minutes. La validation vérifie le délai. |
| E076 | Déplier les critères des badges et vérifier la progression. |
| E077 | Examiner les trophées et copier un texte sans données personnelles. |
| E078 | Voir les XP et le prochain palier. |
| E079 | Filtrer les tentatives, distinguer abandons, échecs, expirations et réussites. |
| E080 | Réclamer une fois le titre honorifique dans la session. |

## Ateliers

| Écran | Fonction disponible et limite |
|---|---|
| E081 | Retourner les cartes et choisir un intervalle de révision en mémoire. |
| E082 | Déplier les notions du circuit et zoomer sur la relation entre grandeurs. |
| E083 | Chercher des formules par terme ou unité et ouvrir la calculatrice. |
| E084 | Calculer, convertir les angles pour les fonctions trigonométriques et réutiliser les résultats. |
| E085 | Tracer quatre fonctions prédéfinies et inspecter un point. La réciproque 1/x est discontinue en zéro. |
| E086 | Choisir entre circuit, lancer et dérivée. Le laboratoire général ouvre aussi les autres modèles disponibles. |
| E087 | Noter une hypothèse puis manipuler le modèle. |
| E088 | Saisir, dessiner, annuler et enregistrer une fiche personnelle sur l’appareil. |
| E089 | Comparer deux pistes d’études sans promesse d’admission. |
| E090 | Rechercher un écran par numéro ou libellé et un cours par titre, discipline ou compétence. |

## Abonnements et assistance

Le parcours standard consulte les droits du compte élève auprès du serveur. Le paiement sur le Web dépend de la configuration du service. Sans activation, le lecteur ne propose aucun achat. Le mode de démonstration des pass se sélectionne à la compilation avec `--dart-define=MISSION_PASS_DEMO=true` hors mode `MISSION_LIVE`. Ses transactions restent fictives et ne donnent aucun droit. **E100 utilise le service d’assistance dans les deux modes.**

| Écran | Fonction disponible et limite |
|---|---|
| E091 | Consulter les droits et la disponibilité des achats. |
| E092 | Comparer les durées et les tarifs des offres disponibles. |
| E093 | Préparer le paiement du pass choisi. Saisir les informations de règlement uniquement chez le prestataire. |
| E094 | Consulter le statut et demander une vérification au serveur. Le retour du prestataire ne suffit pas à confirmer l’achat. |
| E095 | Consulter le justificatif et copier la référence d’une transaction confirmée. |
| E096 | Filtrer les transactions du compte par statut et accéder au détail. |
| E097 | En ligne, appliquer une remise définie côté serveur dans MISSION_COUPONS. MISSION10 reste un exemple hors ligne. |
| E098 | Copier le lien public en ligne. Aucune prime de parrainage. |
| E099 | Consulter les droits et choisir un nouveau pass sans renouvellement automatique. |
| E100 | Envoyer une demande au support, lire les réponses et supprimer une demande après confirmation. |

### E100 · Assistance

Avec un compte élève connecté, ouvrir **Aide commerciale**. Le lecteur charge les demandes de ce compte. Saisir un sujet de 1 à 100 caractères et un message de 1 à 2 000 caractères, puis choisir **Envoyer ma demande**. Ne jamais inclure de mot de passe, code de récupération, coordonnées bancaires ou autres données sensibles. Aucun justificatif de transaction n’est joint automatiquement.

Le serveur accepte jusqu’à cinq demandes ouvertes et conserve au maximum cinquante demandes par compte. Choisir **Actualiser** puis ouvrir la demande pour lire la réponse. Une suppression confirmée efface la demande et sa réponse. Les brouillons ne sont pas enregistrés sur l’appareil. Si l’envoi échoue, le texte reste disponible tant que l’écran est ouvert. En cas de doute, actualiser la liste avant de renouveler l’envoi.

Le lecteur utilise `POST /api/support` avec le jeton de session élève. Les actions sont `list`, `create` et `delete`. Le mode invité propose uniquement la connexion et l’inscription. Aucun ancien ticket de démonstration n’est transmis au serveur.

Depuis `mobile`, exécuter `flutter test test/tools_support_test.dart` pour les scénarios d’assistance avec transport HTTP simulé, ou `flutter test test/tools_test.dart` pour les autres parcours ciblés.
