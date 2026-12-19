# Pass et paiement Mobile Money en Côte d’Ivoire

Le serveur utilise **CinetPay Checkout v2** avec un identifiant de site et une clé API. Cette intégration cible les points d’entrée HTTPS `checkout.cinetpay.com/v2/payment` et `/v2/payment/check`. L’API REST v1 plus récente à clé et mot de passe utilise un contrat différent. Confirmer auprès du prestataire que le site marchand accepte Checkout v2, la devise XOF, le canal MOBILE_MONEY et le retour de la référence ou des métadonnées à la vérification.

Aucun encaissement ni appel au compte marchand n’a servi à valider cette intégration. Les tests utilisent un prestataire simulé. La compatibilité du compte, les opérateurs disponibles et la livraison des notifications restent à valider en environnement de recette isolé avec le prestataire. Ne jamais utiliser des paiements simulés pour attribuer des droits dans la base réelle.

## Activation côté serveur

Le paiement est désactivé par défaut. Pour le service exploité en HTTPS, les prérequis ordinaires du serveur s’appliquent, dont `MISSION_MODE=controlled`, `MISSION_LIVE=1`, le registre des visas et une base privée SQLite ou PostgreSQL. Les paramètres de paiement sont réservés au processus serveur.

| Variable | Valeur |
| --- | --- |
| CINETPAY_ENABLED | 1 uniquement pour activer le service après validation |
| CINETPAY_APIKEY | Clé Checkout du marchand, injectée par un gestionnaire de secrets |
| CINETPAY_SITE_ID | Identifiant numérique délivré pour le site ivoirien |
| CINETPAY_NOTIFY_URL | Valeur de MISSION_ORIGIN suivie de /api/billing/notify |
| CINETPAY_RETURN_URL | Valeur de MISSION_ORIGIN suivie de /app/ |

Le proxy doit autoriser les requêtes du prestataire sur le point de notification et transmettre leur corps sans modification. Le retour du navigateur doit pouvoir atteindre l’application Web. Un retour à l’application ne constitue jamais une preuve de paiement. La clé et les URL de paiement individuelles ne doivent pas apparaître dans les journaux, les fichiers publics ou les paramètres de compilation Flutter. L’URL hébergée de paiement est conservée dans la base privée pour permettre une reprise, puis effacée lors de la confirmation ou du refus. Protéger également les sauvegardes et prévoir une politique de conservation des commandes abandonnées.

## Cours réservés et condition de vente

Une commande exige au moins une leçon publiée dont la dernière version publiée dispose d’un visa d’accès `pass`. Le registre JSON `MISSION_VISAS` associe l’empreinte de chaque document, calculée par `approvals.digest`, aux champs `visa` (référence de la décision pédagogique), `date` (date ISO au plus tard aujourd’hui) et `access` (`free` ou `pass`). Le service ne crée aucun visa. En l’absence de cours éligible, `status` indique `enabled: false` et `create` retourne HTTP 503 avant de contacter le prestataire. Une publication modifiée exige un nouveau visa pour son contenu exact.

En exploitation, le catalogue public `GET /api/lessons` sans session expose uniquement les cours visés `free`. Le catalogue réservé `GET /api/premium` demande le jeton de session de l’élève. Il répond HTTP 401 si la session est absente ou invalide, HTTP 403 en l’absence de pass actif, y compris lorsque la commande est en attente ou le pass arrivé à échéance. Après confirmation, la réponse contient uniquement les leçons visées `pass`. Le retrait d’un visa retire immédiatement la leçon des réponses suivantes, même pour un compte disposant d’un pass valide. Cette vérification ne rappelle pas les documents déjà téléchargés. Retirer la dernière leçon réservée suspend toute nouvelle vente. Prévoir l’information et la prise en charge des abonnés concernés.

## Contrat applicatif

Envoyer un POST JSON sur `/api/billing` avec `Authorization: Bearer <session>`. L’identifiant de l’élève est déduit de la session.

| Corps JSON | Effet |
| --- | --- |
| `{"action":"status"}` | Lecture locale des droits et des 50 dernières commandes |
| `{"action":"create","plan":"7 jours"}` | Création ou reprise d’une commande du même tarif pendant 15 minutes |
| `{"action":"verify","ref":"…"}` | Vérification d’une commande du compte auprès du marchand |

Les prix retenus reprennent les tarifs du prototype. Ils doivent être validés commercialement avant activation. Les montants sont déterminés par le serveur, soit 500 XOF pour 7 jours, 1 500 XOF pour 30 jours et 10 000 XOF pour 12 mois calendaires. Aucun code de réduction ni renouvellement automatique n’est appliqué.

La réponse contient `enabled`, `active`, `expires` et `orders`. Chaque commande comporte `ref`, `plan`, `amount`, `currency`, `status`, `created` et `expires`. Les dates sont en secondes UTC depuis 1970. Une expiration à zéro indique qu’aucun droit n’a été attribué. Les statuts sont PENDING, REFUSED et ACCEPTED. La création fournit aussi `ref` et `paymentUrl`. Seul l’hôte exact checkout.cinetpay.com en HTTPS est accepté. Aucun numéro de téléphone, PIN ou code de validation n’est demandé par ce service.

La lecture reste possible lorsque les paiements sont désactivés. Les opérations de création et de vérification sont alors indisponibles. Un échec de communication ou des données incohérentes entraînent un refus de validation. Conserver la référence et renouveler la vérification après rétablissement du service avant de proposer un nouvel achat.

## Notification et attribution

Le POST `/api/billing/notify` reçoit un formulaire standard contenant `cpm_site_id` et `cpm_trans_id`. Le GET de disponibilité n’accorde aucun droit. La notification sert uniquement à déclencher une vérification indépendante. Le serveur ignore les affirmations de succès et le montant du formulaire. Il interroge directement le prestataire en TLS avec le site marchand configuré et la référence de la commande locale.

Il faut simultanément le code 00, le statut ACCEPTED, le montant exact, la devise XOF et la référence attendue dans transaction_id ou metadata. À la création, les deux champs sont renseignés avec la même référence aléatoire. Toute contradiction entre ces champs ou avec le site marchand empêche l’attribution. Une confirmation est enregistrée une seule fois sous verrou d’écriture transactionnel, même si la notification et la vérification manuelle arrivent ensemble. Le pass commence à la confirmation ou à l’échéance du pass actif si elle est ultérieure.

Pour suspendre les nouvelles opérations, désactiver CINETPAY_ENABLED puis redémarrer. Les échéances déjà enregistrées restent consultables. Réconcilier les commandes en attente après réactivation. La révocation sur remboursement, la gestion des litiges et la facturation fiscale nécessitent des traitements spécifiques. Ce service enregistre le droit du compte et son échéance.

## Vérification locale

Exécuter `python3 -m unittest -v test_billing` depuis la racine du dépôt. Les tests couvrent la configuration absente, l’isolement des comptes, le refus de prix fournis par le client, les liens frauduleux, les indisponibilités réseau, les fausses notifications, les montants et références incohérents, le cumul, le 29 février et les confirmations concurrentes. Les tests HTTP utilisent une base SQLite éphémère sur la boucle locale et remplacent les appels au prestataire. Ils vérifient aussi la suspension des ventes sans visa exact, la séparation des catalogues, le retrait d’un visa et les droits avant confirmation, après confirmation puis après expiration.
