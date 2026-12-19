# Apprentissage connecté

`mobile/lib/learning_live.dart` expose `learningRoutes` et `liveLearning`. Campus fournit les versions des leçons déjà autorisées pour la série et l’examen de la session. Le module ne remplace jamais un catalogue vide par les leçons modèles. Le changement de compte ou de parcours ferme l’accès au contenu de la page.

| Écrans | Opérations |
| --- | --- |
| E010 | Une question disponible par matière. Le bilan local propose de retravailler chaque leçon manquée. |
| E018–E023 | Favoris et historique du campus, copies de cours libres, catalogue par matière, chapitres et reprise dans le lecteur interactif. |
| E024–E026 | Vidéos et pistes associées aux cours, synthèse vocale locale sur navigateur compatible, Android et iOS et documents PDF référencés. |
| E027–E030 | Synthèses des auteurs, notes personnelles du lecteur, quiz par cours et historique des scores. |
| E031–E037 | Recherche, filtres, niveaux par format de réponse, QCM, saisie courte, indices tirés des cours et corrigés. |
| E038–E040 | Dernières erreurs, exercices étoilés, historique local et évaluations synchronisées. |
| E047–E050 | Barèmes signalés, accès au fichier source, entraînement chronométré sur papier, autoévaluation et suggestions de révision. |

## Ressources et limites

L’accès aux copies sans réseau suppose une session encore ouverte. Les cours réservés ne sont pas copiés. Le lecteur réutilise la version téléchargée jusqu’à son remplacement ou sa suppression dans E020. Les copies, favoris, identifiants de questions et 60 derniers bilans sont locaux, sous le préfixe du compte `$owner/campus/`. Les notes reprennent la clé du lecteur, propre au compte, au service, au cours et à sa version. Ce stockage local ne chiffre pas les données. Éviter les informations personnelles sur un appareil partagé.

Une réponse courte exige le texte de référence après suppression des espaces extérieurs et passage en minuscules. Les repères de difficulté distinguent les questions à deux choix, à plusieurs choix et à réponse saisie. Le calcul reprend les points des blocs. Seuls les entraînements portant sur une matière, hors diagnostic, tentent une synchronisation comme exercices. Les bilans locaux gardent la réussite par identifiant de question, sans recopier les réponses saisies. Les résultats du serveur peuvent recouper les résultats locaux.

Le lecteur multimédia Web exige un fichier HTTPS direct joint au cours sur un domaine autorisé. Le navigateur ne charge pas de vidéo fictive si aucun fichier n’est publié. Sur mobile natif, les trois films MISSION peuvent être ouverts dans un lecteur externe. La synthèse vocale du navigateur utilise exclusivement une voix française locale pour les résumés de cours libres. Les documents pédagogiques, sujets et corrigés s’ouvrent dans l’application. L’index local associe chaque référence à un identifiant de document et à son nombre de pages. Pour les nouvelles références, le lecteur consulte l’index public sans transmettre la session ni l’adresse de la source. Un document absent est signalé comme indisponible.

Le lecteur commence à la page référencée et charge une image à la demande. Il garde les trois dernières pages en mémoire pendant la consultation. Le compteur permet de saisir un numéro. Les boutons de zoom et le pincement permettent de grossir la page jusqu’à six fois. Sur clavier, les flèches changent de page et la touche 0 réinitialise le zoom. Les commandes sont accessibles au lecteur d’écran. Les pages numérisées ne fournissent pas de transcription du texte imprimé. E048 ne crée aucune copie persistante du PDF.

Les annales viennent du catalogue public, filtré par examen et série. E049 propose uniquement les sujets avec corrigé complet référencé. Le chronomètre mesure l’intervalle entre le lancement et le retour pour correction. La note saisie sur 20 est une autoévaluation locale, sans transmission comme note officielle.

## Vérification

Depuis `mobile/`, lancer `flutter test --no-pub test/learning_live_test.dart`. Les tests couvrent les 28 routes avec une série technique, la lecture d’une copie sans catalogue, la limitation aux cours libres, la correction des erreurs, les points, les notes et la déconnexion, ainsi que l’autoévaluation sur annale. Les données distantes sont simulées pour ces tests. L’ouverture d’un document, le décodage d’un média et les voix locales restent à vérifier sur les appareils cibles.
