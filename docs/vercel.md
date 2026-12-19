# Site connecté 0.7

Le projet Vercel monexamen sert [l’espace élève](https://monexamen.vercel.app/app/) et [la console](https://monexamen.vercel.app/console.html). La base dédiée monexamen-db est une instance Neon PostgreSQL en région Francfort. Le premier déploiement utilise la CLI depuis une archive filtrée distincte des sources GitHub. Un push GitHub exécute les tests et les compilations, sans déployer automatiquement sur ce projet.

## Configuration

Dans Vercel, ouvrir le projet puis Settings → Environment Variables → Production. Les variables ne doivent jamais être exposées à Flutter ni enregistrées dans Git. Les comptes autorisés du projet peuvent consulter les clés de rôle dans les paramètres. Limiter cet accès et renouveler chaque clé après changement de personnel. Une modification des variables nécessite un nouveau déploiement.

| Variable | Usage |
| --- | --- |
| MISSION_MODE, MISSION_LIVE | controlled et 1 |
| MISSION_ORIGIN | https://monexamen.vercel.app sans barre finale |
| DATABASE_URL | URL PostgreSQL avec TLS fournie par Neon |
| MISSION_AUTHOR, MISSION_REVIEWER | Deux clés distinctes et aléatoires de 64 caractères hexadécimaux |
| MISSION_ADMIN, MISSION_SUPPORT | Clés indépendantes pour l’administration et le traitement des tickets |
| MISSION_REVIEW_SHA256 | Empreinte de content/release.json pour les révisions gratuites |
| MISSION_VISAS | Objet JSON vide au départ |
| GENIUSPAY_ENABLED | 0 jusqu’à validation commerciale, hébergement compatible et qualification du compte marchand |

L’API refuse de fonctionner si la configuration de stockage Vercel manque. Elle ne crée aucune base SQLite éphémère. Les données locales des anciennes versions ne sont pas transférées. Le schéma est créé sur la base dédiée au premier accès. Le compte PostgreSQL doit disposer des droits correspondants. Pour une exploitation durable, séparer le rôle de migration du rôle applicatif, tester sauvegarde et restauration, surveiller les erreurs et mettre en place des limites distribuées en amont. Les quotas en mémoire ne s’appliquent qu’à une instance.

## Révisions gratuites

Exécuter `python release_lessons.py` puis vérifier le manifeste et les [références](validation.md). Le catalogue de révisions utilise les empreintes exactes des cours publiés et la valeur de `sha256sum content/release.json` configurée dans Vercel. Pour désactiver ce canal, retirer MISSION_REVIEW_SHA256 puis redéployer. L’accès par visa reste indépendant.

## Parcours éditorial

1. Lancer le studio local avec `python3 studio.py` et préparer le document dans la banque pédagogique. Vérifier les droits de diffusion et le contenu, puis exporter le cours JSON.
2. Dans la console en ligne, saisir la clé auteur. Importer le JSON et soumettre la leçon.
3. Le relecteur se connecte séparément, corrige par renvoi ou publie. Copier l’empreinte SHA-256 de chaque version publiée.
4. Après validation documentée par la personne compétente, ajouter dans MISSION_VISAS une entrée par empreinte. Chaque valeur contient les champs `visa` (référence de la décision), `date` (AAAA-MM-JJ) et `access` (free ou pass). Redéployer. Une nouvelle version nécessite une nouvelle décision. Pour retirer un cours, vérifier également son absence du manifeste des révisions gratuites avant de redéployer.
5. Contrôler le catalogue public et le catalogue réservé. Les cartes du studio local et les corrections en attente restent exclues. Les références bibliographiques renvoient aux sites des éditeurs.

L’autorisation de lecture des cours réservés est contrôlée par le serveur. La [procédure Genius Pay](billing.md) détaille les conditions de vente. L’offre gratuite Hobby est destinée aux usages non commerciaux. Aucun encaissement ne doit être activé dans cette configuration. Les [tickets](support.md) sont traités dans la console avec la clé d’assistance. Utiliser uniquement des pseudonymes et ne transmettre aucune donnée personnelle dans les tickets de recette.

## Déployer une mise à jour

Avec Flutter 3.38.9, Python 3.12 et la CLI Vercel connectée à l’équipe propriétaire, lancer à la racine du dépôt les commandes suivantes. Choisir un dossier de sortie inexistant.

```sh
bash ops/vercel-build.sh
python3 ops/stage_vercel.py ../mission-release
cd ../mission-release
vercel link --project monexamen --yes
vercel deploy --prod --yes
curl --fail https://monexamen.vercel.app/api/healthz
```

Vérifier aussi /api/lessons, /references.json, /app/ et /console.html. La fonction /api/healthz exécute une requête PostgreSQL. La console est publique à l’ouverture, toutes les opérations privées vérifient la clé côté serveur. Avant un déploiement national, prévoir une identité nominative, une authentification multifacteur, des règles de conservation et suppression des données des mineurs, la revue des transferts internationaux et des essais de charge. Le mode connecté limite la navigation aux parcours intégrés. Les [espaces partagés](community-live.md) utilisent des invitations et des habilitations dédiées. La vérification de la filiation et des titres professionnels reste externe. Les examens nationaux surveillés restent hors périmètre.

## État du pilote 0.7

Les 303 révisions des treize disciplines sont publiées gratuitement. Les contenus et références retournés par l’API ont été comparés aux 303 entrées du manifeste. La revue interne distingue 264 correspondances directes et 39 appuis, dont 12 remplacements. L’onglet **Corrigés BAC** des deux rôles permet de comparer les 28 propositions et leurs douze illustrations avec les sujets en ligne. Les deux dossiers partiels de physique appliquée F2 sont signalés. Ces propositions ne donnent aucun visa aux leçons.

Le catalogue public de 272 références concerne 231 fiches d’annales et 41 exemples ou formats. Les liens ouvrent les ressources des éditeurs. Les documents peuvent être regroupés entre plusieurs séries. Ne pas republier de document sans droit de diffusion. Les traitements liés à la scolarité, aux mineurs ou aux paiements nécessitent une validation distincte avant toute ouverture nationale.
