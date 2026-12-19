# Parcours connecté 0.8

Le client compilé avec MISSION_LIVE=true démarre sur l’initialisation. Le Web garde le logo jusqu’à la première image Flutter. La lecture des préférences locales détermine si le parcours de découverte doit s’afficher. Aucun délai ni compte à rebours n’est imposé. Le formulaire permet de revoir la présentation et de créer ou récupérer un compte. Seul un pseudonyme est demandé. Conserver le code de récupération dans un lieu sûr.

## Catalogue et profil

À la première connexion, choisir le BEPC ou le BAC. Pour le BAC, préciser la série. Le profil reste modifiable dans Profil. La rubrique Explorer regroupe les cours, exercices, devoirs, interrogations et jeux. Les filtres permettent de sélectionner une matière, chercher sans accents, trier par titre ou revenir aux favoris et aux consultations récentes. Les favoris et les 60 dernières consultations restent sur l’appareil, isolés par compte.

Le client applique les [règles par série](series.md) aux révisions publiées. Pour une nouvelle leçon BAC bénéficiant d’une décision documentée, le serveur accepte dans son entrée MISSION_VISAS un champ facultatif `"series": ["F2","GC2"]` avec les séries exactes. Sans ciblage explicite, les pages de référence du manifeste de révision déterminent l’éligibilité. Un cours BAC sans indication exploitable reste hors des parcours ciblés. Redéployer le serveur après modification du registre. Le client n’a pas à être recompilé.

## Évaluations

Les exercices et jeux donnent une rétroaction en cours de séance. Les devoirs blancs permettent de relire les réponses. Les interrogations sont chronométrées. Ces entraînements sont composés à partir des questions disponibles dans les leçons du parcours. Les résultats sont déclarés par le client et ne constituent pas des notes officielles. Les copies ne sont pas transmises à un enseignant.

L’API POST /api/study requiert la session de l’élève. Les opérations get, set et result renvoient le profil et ses 200 derniers résultats tous parcours confondus. Le serveur conserve le type, la matière, le score, le total, l’examen, la série et la date UTC. Aucun texte de réponse n’est requis. La suppression du compte efface ces lignes. Le tableau de progression présente les résultats du parcours actuel. Les sauvegardes facultatives des leçons restent distinctes.

## Laboratoire

Dans Labo 3D, essayer « pendule », « longueur 2 m » puis « démarrer ». Le classificateur local utilise des exemples de commandes, des mots et des trigrammes. Les commandes pilotent les modèles physiques disponibles sans exécution de code fourni par l’utilisateur ni transfert du texte à un fournisseur. Les scènes représentent un tir de projectile, un pendule et un satellite. Les tailles et la vitesse de lecture sont adaptées à la représentation pédagogique.

## Limites du pilote

Les 150 vues de recette restent accessibles à la compilation de démonstration. Les parcours connectés couvrent les fonctions décrites ici et les [espaces partagés](community-live.md). Les classements nationaux, la surveillance des examens, l’authentification institutionnelle, la correction certifiée par un professeur et l’encaissement ne sont pas ouverts. Utiliser des comptes de test avant validation des conditions de traitement des données des mineurs.
