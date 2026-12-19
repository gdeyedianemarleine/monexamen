# Laboratoire 3D et création de scénarios

Ouvrir **Laboratoire 3D**, choisir **Tir**, **Pendule** ou **Orbite**, puis **Créer un scénario**. Le mode « Comparer deux essais » invite à prédire une variation, puis à revoir les deux configurations. « Retrouver un réglage » utilise une mesure cible que les curseurs peuvent effectivement reproduire. Les boutons de lecture, de vitesse et de caméra permettent d’explorer la scène.

## Ce qui fonctionne hors ligne

- **Générer hors ligne** combine des contextes écrits à l’avance avec des paramètres tirés dans les domaines permis du simulateur. Aucun compte ni secret n’est requis. Ce générateur procédural utilise les mêmes règles de validité que le mode en ligne.
- **Assistant IA local** classe des intentions en français par proximité cosinus sur des mots et trigrammes pondérés par TF-IDF. « Vitesse 18 m/s », « angle 33° », « pendule », « longueur 1,25 m », « altitude 800 km », « ralenti », « formule » et « indice » sont des exemples. Le texte libre est traité sur l’appareil. Il ne déclenche aucune requête au fournisseur.
- **Calculs et correction** sont réalisés dans Flutter. Pour le tir sans frottements, la portée vaut v₀² sin(2θ)/g. Le pendule suit l’équation non linéaire θ″ = −g sin(θ)/L, intégrée par Runge-Kutta d’ordre quatre. Sa période est calculée par la moyenne arithmético-géométrique. Le satellite suit une orbite circulaire de période 2π√(r³/μ), avec r en kilomètres et μ = 398 600 km³/s². La lecture orbitale démarre à 600 fois le temps réel.
- **Visualisation** par projection en perspective avec rotation et zoom. Les ombres, la texture du globe et la rotation du ballon illustrent les expériences. La surface du globe est synthétique et sans précision géographique. Les objets sont agrandis pour rester visibles. La rotation décorative de la balle ne modifie pas la trajectoire.

## Activation facultative sur le serveur

Le service est désactivé par défaut. Il exige une session élève, le choix explicite « Autoriser une fois » dans l’application, `MISSION_AI_ENABLED=1` et les secrets du fournisseur sélectionné. Les variables sont réservées au processus serveur. Ne jamais les mettre dans les ressources publiques, les arguments Flutter ou les journaux.

| MISSION_AI_PROVIDER | Variables serveur | API et modèle |
|---|---|---|
| `openai` ou variable absente | `OPENAI_API_KEY` | [Responses](https://platform.openai.com/docs/api-reference/responses/create), `gpt-4.1-mini`, stockage désactivé par `store: false`, maximum 320 jetons de sortie |
| `neon` | `NEON_AI_GATEWAY_BASE_URL` et `NEON_AI_GATEWAY_TOKEN` | [Neon AI Gateway](https://neon.com/docs/ai-gateway/models/gpt-5-4-nano), `/v1/chat/completions`, `gpt-5-4-nano`, maximum 640 jetons de sortie |

L’origine Neon doit être un sous-domaine HTTPS de `neon.tech` sans port, identifiant, chemin, requête ou fragment. L’API ne suit aucune redirection et ne bascule jamais automatiquement vers un autre fournisseur. L’accès aux modèles dépend du compte, de la région et des crédits. Contrôler les budgets chez le fournisseur avant activation. Pour arrêter la génération externe, remettre `MISSION_AI_ENABLED=0` et redémarrer ou redéployer.

Le serveur réserve **5 essais par compte et 200 au total par jour UTC** dans la table persistante `throttles`, dans une transaction précédant l’appel réseau. Une requête réservée est comptabilisée même en cas d’échec en amont. Les refus de validation ou de configuration ne consomment pas ce quota. Les compteurs sont indexés par empreinte et expirent à minuit UTC. La suppression d’un compte retire son compteur individuel. Le serveur applique également son contrôle de fréquence par adresse IP.

## Cycle d’une demande et protection des mineurs

1. L’élève choisit une expérience et un objectif prédéfinis. Il peut annuler ou utiliser le générateur local. L’accord est demandé de nouveau à chaque génération externe.
2. Le client authentifié adresse un POST JSON à `/api/lab-ai`, par exemple `{"scene":"pendulum","goal":"target","consent":true}`. Les seules scènes sont `projectile`, `pendulum` et `orbit`. Les objectifs sont `compare` et `target`. Tout champ supplémentaire entraîne un rejet.
3. Seuls des éléments de scénario sélectionnés parmi des textes fixes et le schéma contraint sont transmis au modèle. Le jeton élève, son identifiant, les commandes libres, les résultats scolaires et l’adresse IP du terminal ne font pas partie de la requête au modèle.
4. Le fournisseur génère une phrase de contexte, deux réglages, un angle, un ordre de visite, un point de vue et une ambiance lumineuse. Le serveur puis Flutter vérifient le format, les valeurs autorisées et les unités. La longueur du pendule est échangée en centimètres entiers puis convertie en mètres. Le champ `scenario` renvoyé ne contient ni URL, ni code exécutable, ni réponse numérique dictée par le modèle.
5. La phrase de contexte est affichée comme une proposition à vérifier. Les contraintes de format ne certifient pas sa justesse pédagogique. Le scénario reste en mémoire dans la vue. L’application ne conserve pas de conversation externe. Les éventuelles obligations de conservation chez le prestataire sont à examiner séparément.

L’accord ponctuel dans l’interface n’atteste pas l’autorisation du représentant légal. L’exploitant doit vérifier les règles de son établissement, les conditions d’âge et de traitement des données du fournisseur et les autorisations nécessaires avant ouverture à des mineurs. En cas de doute, conserver le mode hors ligne.

Les réponses HTTP distinguent les champs invalides (400), la session absente ou expirée (401), l’absence d’accord (403), les limites d’utilisation (429), l’indisponibilité ou une réponse non conforme du fournisseur (502) et la désactivation côté serveur (503). Une erreur ne provoque pas de relance payante.

## Vérification sans appel facturé

Depuis la racine du projet, exécuter `python3 -m unittest -v test_lab_ai`. Dans `mobile`, exécuter `flutter test test/lab3d_test.dart test/lab3d_scenario_test.dart`. Les tests utilisent des réponses simulées pour les deux fournisseurs. Ils incluent le trajet HTTP local, la persistance des quotas entre requêtes, le refus des domaines non conformes, l’annulation avant envoi, la cohérence des cibles générées et la correction sur l’appareil. Ils ne valident ni les crédits ni la disponibilité réelle d’un modèle sur un compte marchand.
