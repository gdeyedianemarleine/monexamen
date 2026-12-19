# Parcours E051 à E100

Le lecteur utilise le catalogue embarqué au moment de la compilation. Une publication ultérieure du studio ne rafraîchit pas encore cet index. L’assistant extrait les passages des cours disponibles. Ses réponses ne sont pas générées. La recherche s’effectue sur l’appareil et tolère les accents et certains pluriels. Elle classe les documents selon les termes communs au titre, à la compétence et aux passages, puis privilégie les blocs correspondant au mode demandé.

La copie d’examen, le cahier et les transactions de test sont enregistrés dans les préférences de l’appareil sous une clé propre au compte. Le mode invité partage un espace invité sur cet appareil. Le dialogue et les défis restent en mémoire jusqu’au changement de profil ou à la fermeture. Les demandes d’assistance envoyées sont conservées sur le serveur. Les préférences locales ne sont pas un coffre-fort chiffré. N’y déposer aucune information sensible.

## Guide de révision

| Écran | Fonction disponible et limite |
|---|---|
| E051 | Parcourir les titres du niveau et de la matière sélectionnés, sans quota. |
| E052 | Poser une question par mots-clés, choisir la démarche, interrompre la lecture progressive et signaler localement. |
| E053 | Sélectionner parmi les 13 disciplines, BEPC ou BAC et trois intentions de recherche. |
| E054 | Recopier un énoncé depuis une photo. Caméra non connectée. |
| E055 | Corriger et confirmer le texte puis inspecter les termes. OCR indisponible. |
| E056 | Coller du texte brut et retenir les paragraphes utiles, jusqu’à vingt. Pas de lecteur PDF dans cet écran. |
| E057 | Dicter en français dans un navigateur compatible, arrêter, corriger et confirmer. La saisie manuelle reste toujours disponible. |
| E058 | Rechercher, renommer, supprimer ou reprendre un fil pendant la session. |
| E059 | Consulter jusqu’à trois passages de la dernière question avec titre, niveau, bloc, source et contexte. Une recherche infructueuse ne crée aucune citation. |
| E060 | Régler le mode de réponse et l’historique des nouveaux fils. Français uniquement. |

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
| E097 | Essayer le code MISSION10 en démonstration uniquement. |
| E098 | Tester une invitation locale en démonstration uniquement. |
| E099 | Consulter les droits et choisir un nouveau pass sans renouvellement automatique. |
| E100 | Envoyer une demande au support, lire les réponses et supprimer une demande après confirmation. |

### E100 · Assistance

Avec un compte élève connecté, ouvrir **Aide commerciale**. Le lecteur charge les demandes de ce compte. Saisir un sujet de 1 à 100 caractères et un message de 1 à 2 000 caractères, puis choisir **Envoyer ma demande**. Ne jamais inclure de mot de passe, code de récupération, coordonnées bancaires ou autres données sensibles. Aucun justificatif de transaction n’est joint automatiquement.

Le serveur accepte jusqu’à cinq demandes ouvertes et conserve au maximum cinquante demandes par compte. Choisir **Actualiser** puis ouvrir la demande pour lire la réponse. Une suppression confirmée efface la demande et sa réponse. Les brouillons ne sont pas enregistrés sur l’appareil. Si l’envoi échoue, le texte reste disponible tant que l’écran est ouvert. En cas de doute, actualiser la liste avant de renouveler l’envoi.

Le lecteur utilise `POST /api/support` avec le jeton de session élève. Les actions sont `list`, `create` et `delete`. Le mode invité propose uniquement la connexion et l’inscription. Aucun ancien ticket de démonstration n’est transmis au serveur.

Depuis `mobile`, exécuter `flutter test test/tools_support_test.dart` pour les scénarios d’assistance avec transport HTTP simulé, ou `flutter test test/tools_test.dart` pour les autres parcours ciblés.
