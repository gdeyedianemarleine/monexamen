# Pass et paiement GeniusPay en Côte d’Ivoire

Le serveur utilise le [guichet hébergé GeniusPay V3](https://docs.geniuspay.ci/) et son [API REST v2](https://docs.geniuspay.ci/geniuspay-v3-guide-ia.md). Il crée un paiement avec `POST https://api.geniuspay.ci/v2/payments/initiate`, sans imposer d’opérateur, pour le pays CI et la devise XOF. Le réglage `fee_bearer=merchant` met les frais à la charge du marchand. La confirmation passe par une requête authentifiée indépendante `GET https://api.geniuspay.ci/v2/payments/{reference}`.

Aucun encaissement réel ne fait partie de la recette automatisée. Le contrôle du compte utilise uniquement GET /v2/account. Les tests utilisent un prestataire simulé. La compatibilité du compte, les opérateurs disponibles et la livraison des notifications restent à valider en environnement de recette isolé avec le prestataire. Ne jamais utiliser des paiements simulés pour attribuer des droits dans la base réelle.

## Configuration sur Vercel

1. Ouvrir le projet monexamen, Settings → Environment Variables. Filtrer sur Production. Vérifier les noms sans dévoiler les valeurs.
2. Dans le [tableau de bord Genius Pay](https://dash.geniuspay.ci/), sélectionner la même application marchande en mode Live. Ouvrir Intégration → Clés API puis Intégration → Webhooks. Enregistrer le webhook HTTPS décrit ci-dessous. Vérifier les événements dans son historique.
3. En cas de rotation, dans Vercel utiliser Edit ou Add Environment Variable, Production, Sensitive, puis Save. Utiliser GENIUSPAY_API_SECRET et GENIUSPAY_WEBHOOK_SECRET. L’ancien nom GENIUSPAY_SECRET_KEY reste accepté. Deux clés différentes désactivent le connecteur.
4. Garder MISSION_PASS_SALES à 0 pendant la recette. Pour contrôler le compte, activer GENIUSPAY_ENABLED sans ouvrir les ventes. Ouvrir Deployments → … → Redeploy après une modification. L’offre Hobby ne permet pas l’exploitation commerciale. Prévoir une offre adaptée avant la vente.

## Activation côté serveur

Le paiement est désactivé par défaut. Pour le service exploité en HTTPS, les prérequis ordinaires du serveur s’appliquent, dont `MISSION_MODE=controlled`, `MISSION_LIVE=1`, le registre des visas et une base privée SQLite ou PostgreSQL. Les paramètres de paiement sont réservés au processus serveur.

| Variable | Valeur |
| --- | --- |
| GENIUSPAY_ENABLED | 1 pour le connecteur, la vérification et les notifications |
| MISSION_PASS_SALES | 1 pour les ventes après validation commerciale. Le défaut est 0. |
| GENIUSPAY_API_SECRET | Clé secrète Live de l’application marchande, préfixe sk_live_ |
| GENIUSPAY_WEBHOOK_SECRET | Secret du webhook Live, préfixe whsec_ |
| GENIUSPAY_RETURN_URL | Valeur de MISSION_ORIGIN suivie de /app/ pour les retours de succès et d’annulation |

Dans le tableau de bord GeniusPay, configurer le webhook HTTPS de l’application Live à l’adresse de MISSION_ORIGIN suivie de `/api/billing/notify`. Sélectionner les événements de transaction, notamment `transaction.completed`, `transaction.failed` et `transaction.cancelled`. La clé secrète sert à l’authentification Bearer des requêtes serveur. La clé publique seule, les clés de transfert et les clés Sandbox ne sont pas acceptées. Une application ou un compte marchand non validé ne permet pas les encaissements réels.

Le proxy doit autoriser les requêtes du prestataire sur le point de notification et transmettre leur corps sans modification. Le retour du navigateur doit pouvoir atteindre l’application Web. Un retour à l’application ne constitue jamais une preuve de paiement. La clé et les URL de paiement individuelles ne doivent pas apparaître dans les journaux, les fichiers publics ou les paramètres de compilation Flutter. L’URL hébergée de paiement est conservée dans la base privée pour permettre une reprise, puis effacée lors de la confirmation ou du refus. Protéger également les sauvegardes et prévoir une politique de conservation des commandes abandonnées.

## Cours réservés et condition de vente

Une commande exige au moins une leçon publiée dont la dernière version publiée dispose d’un visa d’accès `pass`. Le registre JSON `MISSION_VISAS` associe l’empreinte de chaque document, calculée par `approvals.digest`, aux champs `visa` (référence de la décision pédagogique), `date` (date ISO au plus tard aujourd’hui) et `access` (`free` ou `pass`). Le service ne crée aucun visa. En l’absence de cours éligible, `status` indique `enabled: false` et `create` retourne HTTP 503 avant de contacter le prestataire. Une publication modifiée exige un nouveau visa pour son contenu exact.

En exploitation, le catalogue public `GET /api/lessons` sans session expose les cours visés `free` et les révisions MISSION du manifeste activé sans visa distinct. Le catalogue réservé `GET /api/premium` demande le jeton de session de l’élève. Il répond HTTP 401 si la session est absente ou invalide, HTTP 403 en l’absence de pass actif, y compris lorsque la commande est en attente ou le pass arrivé à échéance. Après confirmation, la réponse contient uniquement les leçons visées `pass`. Le visa prime sur le manifeste. Après retrait du visa et redéploiement, une activité du manifeste actif redevient gratuite. Pour retirer totalement une activité, la retirer également du manifeste et renouveler son empreinte. Cette vérification ne rappelle pas les documents déjà téléchargés. Retirer la dernière leçon réservée suspend toute nouvelle vente. Prévoir l’information et la prise en charge des abonnés concernés.

## Contrat applicatif

Envoyer un POST JSON sur `/api/billing` avec `Authorization: Bearer <session>`. L’identifiant de l’élève est déduit de la session.

| Corps JSON | Effet |
| --- | --- |
| `{"action":"status"}` | Lecture locale des droits et des 50 dernières commandes |
| `{"action":"create","plan":"7 jours"}` | Création ou reprise d’une commande du même tarif pendant 15 minutes |
| `{"action":"verify","ref":"…"}` | Vérification d’une commande du compte auprès du marchand |

Les prix retenus reprennent les tarifs du prototype. Ils doivent être validés commercialement avant activation. Les montants sont déterminés par le serveur, soit 500 XOF pour 7 jours, 1 500 XOF pour 30 jours et 10 000 XOF pour 12 mois calendaires. Aucun code de réduction ni renouvellement automatique n’est appliqué.

La réponse contient `enabled`, `active`, `expires` et `orders`. Chaque commande comporte `ref`, `plan`, `amount`, `currency`, `status`, `created` et `expires`. Les dates sont en secondes UTC depuis 1970. Une expiration à zéro indique qu’aucun droit n’a été attribué. Les statuts sont PENDING, REFUSED et ACCEPTED. La création fournit aussi `ref` et `paymentUrl`. Seul l’hôte exact pay.geniuspay.ci en HTTPS est accepté. Aucun numéro de téléphone, PIN ou code de validation n’est demandé par ce service.

La lecture reste possible lorsque les paiements sont désactivés. Les opérations de création et de vérification sont alors indisponibles. Un échec de communication ou des données incohérentes entraînent un refus de validation. Conserver la référence et renouveler la vérification après rétablissement du service avant de proposer un nouvel achat.

## Notification et attribution

Le serveur enregistre avant l’appel une référence aléatoire et une clé d’idempotence UUID v4. Une reprise du même plan dans les 15 minutes réutilise l’URL validée ou, en cas de réponse perdue, la même référence et la même clé. Cette durée correspond à celle du lien de paiement. L’identifiant de transaction GeniusPay est conservé séparément dans `genius_transactions`. Après un délai plus long, vérifier la commande précédente avant toute nouvelle tentative. Les anciennes commandes sans transaction GeniusPay ne peuvent pas être confirmées par ce connecteur.

Le POST `/api/billing/notify` reçoit le JSON brut. Le serveur contrôle les en-têtes `X-GeniusPay-Signature` au format `t=…,v1=…`, `X-GeniusPay-Timestamp` et `X-GeniusPay-Delivery`. Il compare en temps constant la signature HMAC-SHA256 sur l’horodatage, un point et les octets d’origine. L’écart toléré est de cinq minutes. Les livraisons traitées sont enregistrées dans `genius_deliveries` pour ignorer les doublons. Le champ `transaction_ref` est utilisé pour retrouver la commande. Une référence inconnue est acquittée sans attribution. Une erreur temporaire du prestataire produit une réponse 5xx pour permettre un nouvel envoi.

Une notification signée déclenche la même vérification indépendante que le bouton de mise à jour. Seul le statut `completed` peut activer le pass, après vérification du montant entier, de la devise XOF, de la référence de commande et de l’identifiant de transaction conservé à la création. Une réponse Sandbox est refusée. Les statuts intermédiaires ne débloquent aucun contenu. La confirmation est enregistrée une seule fois sous verrou transactionnel même si les deux voies de vérification sont simultanées. Le pass commence à la confirmation ou à l’échéance du pass actif si elle est ultérieure.

Pour suspendre les nouvelles opérations, désactiver GENIUSPAY_ENABLED puis redémarrer. Les échéances déjà enregistrées restent consultables. Réconcilier les commandes en attente après réactivation. La révocation sur remboursement, la gestion des litiges et la facturation fiscale nécessitent des traitements spécifiques. Ce service enregistre le droit du compte et son échéance.

## Vérification locale

Exécuter `python3 -m unittest -v test_billing` depuis la racine du dépôt. Les tests couvrent la configuration absente, l’isolement des comptes, le refus de prix fournis par le client, les liens frauduleux, les indisponibilités réseau, le vecteur de signature publié par GeniusPay, le rejet des notifications altérées ou périmées, la déduplication, les montants et références incohérents, le cumul, le 29 février et les confirmations concurrentes. Les tests HTTP utilisent une base SQLite éphémère sur la boucle locale et remplacent les appels au prestataire. Ils vérifient aussi la suspension des ventes sans visa exact, la séparation des catalogues, le retrait d’un visa et les droits avant confirmation, après confirmation puis après expiration.


## Contrôle en lecture seule

Après déploiement, depuis une session Vercel autorisée sur monexamen, lancer
`vercel env run -e production -- python ops/check_merchant.py`. L’action
`merchantStatus` de `/api/operations` exige le rôle ADMIN. Elle consulte uniquement
le point de terminaison officiel du compte et expose des indicateurs, sans clé,
nom de marchand ni identifiant de transaction. Vérifier le statut HTTP 200,
l’environnement live, les deux états actifs et la concordance de l’URL du webhook.
Un refus HTTP ou un champ absent ne confirme pas l’activation. Un test réel de
livraison du webhook par le prestataire reste distinct.

Le connecteur peut être actif pendant que les ventes sont fermées. Le commutateur
commercial et les cours visés sont tous les deux nécessaires. Vérifier aussi le
traitement des remboursements après confirmation et les conditions d’utilisation
de l’hébergement avant toute vente. Les opérations d’encaissement ne doivent pas
être utilisées pour diagnostiquer le compte.
