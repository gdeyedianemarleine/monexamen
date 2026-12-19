# Données des mineurs et charge du service

**Décision recommandée.** Garder les essais sur comptes fictifs tant que l’opérateur n’a pas validé l’information des familles, les habilitations, les durées de conservation et les conditions d’hébergement. Les mesures ci-dessous portent sur un seul serveur local. Elles ne suffisent pas à dimensionner un déploiement national.

## Périmètre

Revue interne du code Python et Flutter, de la console Web, du conditionnement Vercel et des configurations du dépôt. Les tests ont utilisé uniquement la boucle locale, PostgreSQL de test et des identités synthétiques. Aucun accès au site déployé, à la base hébergée, aux secrets de production ou aux systèmes des prestataires. L’état des droits réels, le chiffrement de l’hébergeur, les journaux externes et la conformité juridique restent à contrôler séparément.

## Données, destinataires et suppression

| Parcours | Données et accès observés | Point de contrôle |
| --- | --- | --- |
| Compte, `accounts.py` et `mobile/lib/account.dart` | Pseudonyme, identifiant opaque, mot de passe dérivé par scrypt avec sel individuel. Le serveur conserve des empreintes du code de récupération et des jetons. Au plus cinq sessions par compte, valables douze heures. | Le pseudonyme peut identifier un élève. Recommander un nom d’emprunt et protéger l’affichage du code de récupération sur les appareils partagés. |
| Travail local, `student_store.dart`, `main.dart`, `tools_workshop.dart` | Préférences non chiffrées par l’application, séparées par compte. Le profil invité est commun sur l’appareil. Résultats, notes, dessins et repères de lecture utilisent plusieurs clés. | Vérifier après redémarrage la désactivation de la mémorisation invitée et l’effacement du profil, y compris le cahier E088. La déconnexion laisse les données locales. |
| Sauvegarde, `progress.py` et `student_sync.dart` | L’élève déclenche l’envoi des diagnostics, étapes de lecture, résultats, exercices et réponses. Les notes personnelles et l’agenda sont exclus de cette projection. Une révision évite d’écraser une sauvegarde plus récente. | Le remplacement par un objet vide conserve une révision. Les résultats déclarés par le client ne sont pas des notes certifiées. |
| Familles et classes, `community_api.py` | Le code d’association à usage unique expire après dix minutes. Le parent associé, le responsable de classe et les enseignants autorisés voient le pseudonyme et des compteurs, sans les réponses détaillées. Un élève ne reçoit pas la liste des camarades. | La possession d’un code ne prouve ni l’autorité parentale ni la qualité d’enseignant. La révocation coupe les lectures futures. Le journal utilise des références opaques et purge les événements de plus de 90 jours lors des mutations. |
| Assistance, `support_api.py` | Le texte libre et la réponse sont conservés. La file omet l’identifiant du compte et le pseudonyme. En mode connecté contrôlé, les actions de traitement utilisent la clé de support distincte. | Cinq demandes ouvertes, cinquante conservées par compte. Ce plafond ne définit aucune durée. Prévoir le signalement et la suppression des informations sensibles reçues accidentellement. |
| Suppression et paiements, `privacy.py`, `billing.py` | La suppression exige une session et le mot de passe. Elle retire le compte, les sessions, la progression, les tickets et les associations de la base active. Les enregistrements financiers sont séparés et gardent la référence opaque. | Définir la durée des commandes en attente, retirer les liens de règlement périmés et minimiser les traces financières. La suppression du compte ne rappelle ni les copies locales d’autres appareils ni les sauvegardes de l’hébergeur. |

## Priorités avant accueil de mineurs

1. **Information et autorisations.** Afficher avant la création du compte une notice compréhensible par l’élève et son responsable. Identifier l’opérateur et son contact, les finalités, les destinataires, les durées et les voies d’accès et de suppression. Faire valider les formalités locales, l’éventuelle autorisation du représentant légal et les transferts internationaux. Le consentement au stockage local d’E004 ne couvre pas ces décisions.
2. **Partage familial et scolaire.** Faire vérifier les établissements, leurs responsables et le cadre des associations familiales. Afficher les destinataires avant tout partage. Sur un appareil partagé, tester la révocation, la fermeture des anciens écrans et l’absence de données du précédent profil après changement de compte.
3. **Accès du personnel.** Séparer l’assistance, l’administration et la publication. Les clés de service partagées n’attribuent pas les opérations à une personne. Prévoir identités individuelles, second facteur, révocation, traçabilité sans texte libre et procédure de traitement des signalements.
4. **Conservation et exploitation.** Tester une restauration isolée avec réapplication des suppressions. Vérifier la purge périodique des sauvegardes et journaux, les accès de l’hébergeur et les règles de transfert. Examiner aussi les journaux du proxy. Le gestionnaire Python limite ses événements aux métadonnées, sans corps ni jeton. Le conditionnement `ops/stage_vercel.py` recopie une liste de fichiers et le répertoire public, qui doit être contrôlé avant diffusion.
5. **Montée en charge.** Les compteurs en mémoire et le plafond de 32 connexions sont propres au processus. Vérifier des limites coordonnées entre instances, y compris les écoles derrière une même adresse. Mesurer séparément la connexion simultanée, les écritures PostgreSQL sérialisées par verrou transactionnel et le coût de transfert du catalogue complet.

## Essai local reproductible

Depuis la racine du dépôt, utiliser un PostgreSQL local de test avec un rôle pouvant créer un schéma. Cet exemple suppose une authentification locale déjà autorisée par socket Unix. Adapter le répertoire du socket si nécessaire. Utiliser une base dédiée vide.

```sh
python -m pip install -r requirements.txt
createdb -h /var/run/postgresql mission_bench
export TEST_DATABASE_URL='postgresql:///mission_bench?host=/var/run/postgresql'
python -m unittest -v test_bench
for essai in 1 2 3
do
  python ops/bench.py --users 12 --rounds 3 --lessons 32
  python ops/bench.py --users 8 --rounds 4 --lessons 32
  python ops/bench.py --users 1 --rounds 4 --lessons 32
  python ops/bench.py --users 8 --rounds 4 --lessons 64
done
```

Le script accepte uniquement `bench` ou `mission_bench` sur un socket Unix ou une IP de bouclage explicite. Il remplace la configuration du processus pour la durée du test, crée un schéma aléatoire, puis le retire en fin d’essai. Le service HTTP démarre sur 127.0.0.1 avec un port éphémère. Aucun nom de serveur HTTP distant n’est paramétrable. Les paiements sont désactivés.

Chaque essai publie des variantes de l’exemple du dépôt dans le schéma de test. Les autorisations de lecture sont fictives. Les inscriptions séquentielles, la création d’une demande par élève et les déconnexions figurent dans `outside_measurement`. Les élèves démarrent ensemble. Chaque cycle lit le catalogue public, relit la sauvegarde, enregistre une progression versionnée avec une vingtaine de résultats, puis vérifie la demande du compte. Les pauses de 25 à 45 ms simulent une séance accélérée. Une réponse inattendue ou une incohérence interrompt l’essai.

## Mesures obtenues

Python 3.12.14, psycopg 3.2.12, PostgreSQL 16.2 sur socket Unix. Le client et le serveur partagent la même machine Linux avec un quota de quatre processeurs. Les douze essais avec une file d’écoute de 32 ont renvoyé **1 248 réponses HTTP 200** dans les parcours chronométrés. Les débits incluent les pauses. Les latences incluent l’ouverture de la connexion HTTP et la lecture complète de la réponse, sans le décodage JSON du client. Les débits, p50 et p95 indiqués sont les médianes de trois essais par scénario. Les quantiles sont calculés au rang supérieur. La dernière colonne est le pic des trois essais.

| Élèves | Cours | Cycles par élève | Requêtes sur 3 essais | Requêtes/s | p50 en ms | p95 en ms | Pic en ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 32 | 4 | 48 | 32,63 | 6,48 | 9,34 | 10,31 |
| 8 | 32 | 4 | 384 | 194,99 | 8,56 | 36,45 | 51,60 |
| 12 | 32 | 3 | 432 | 214,52 | 16,26 | 62,23 | 122,53 |
| 8 | 64 | 4 | 384 | 158,74 | 13,23 | 56,07 | 96,54 |

À douze élèves et 32 cours, la première série d’essais avec la file par défaut de Python avait atteint 1 050,20 ms de pointe et 52,58 ms de p95 médian. Après passage à 32, la pointe observée baisse à 122,53 ms et le p95 médian augmente à 62,23 ms. La machine était partagée et les séries ne suffisent pas à isoler la cause de chaque variation.

À huit élèves, doubler le catalogue fait passer le p95 médian de la seule lecture des cours de 47,38 à 87,14 ms. Une pagination ou un mécanisme de mise à jour différentielle méritent une mesure distincte. Chaque salve chronométrée dure moins d’une seconde avec la file à 32. Ces débits ne représentent donc pas une capacité soutenue. Les essais excluent le proxy distant, TLS, les démarrages à froid, les réseaux mobiles, l’interface Flutter, le prestataire de paiement et les opérations commerciales.

### Essai complémentaire à 303 cours

Une exécution de `python ops/bench.py --users 8 --rounds 3 --lessons 303` a utilisé 303 variantes synthétiques de la leçon d’exemple. Le volume de chaque document du futur catalogue national peut différer. Les 96 requêtes chronométrées ont toutes renvoyé HTTP 200 en 1,941 s, soit 49,46 requêtes/s. Médiane de 71,46 ms, p95 de 315,71 ms et maximum de 550,08 ms. Les 24 lectures du catalogue ont transféré 24 541 056 octets sur les 24 691 640 octets de corps de réponse. Leur p95 de 534,51 ms justifie de traiter en priorité la lecture du catalogue.

### Vérifications de confidentialité

Les 30 tests locaux des modules `test_bench`, `test_accounts`, `test_progress`, `test_support_api`, `test_community_api` et `test_pg_store` ont réussi avec PostgreSQL de test disponible. Le cahier E088 tient désormais compte de la préférence de mémorisation du profil invité, à la lecture comme à l’écriture. Les deux scénarios de `flutter test test/workshop_privacy_test.dart` ont réussi. Désactiver la mémorisation ne supprime pas les anciennes notes du stockage. Utiliser l’effacement du profil pour les retirer.
