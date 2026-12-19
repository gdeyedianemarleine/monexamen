# Contrôle interne du catalogue MISSION

Les 599 versions examinées se répartissent entre 383 activités qui exercent directement une notion des progressions DPFC 2026–2027, 56 appuis et 160 activités sans référentiel approprié dans le corpus. Les rattachements documentaires ne valent ni visa ni validation exhaustive des solutions. Une même page peut concerner plusieurs thèmes. Une série non indiquée dans les filtres ne prouve pas que la leçon s’applique à toutes les séries.

Le registre [des compléments](../content/dpfc/complements.json) rattache 72 activités supplémentaires, dont 60 directes et 12 en appui. Les appuis comprennent notamment des prérequis en calcul numérique, des raisonnements sur la poussée dans un fluide et le dénombrement pour les probabilités. Les rappels d’allemand 103 et 104 renvoient à la seconde et à la première.

| Périmètre | Activités | Suite à donner |
|---|---:|---|
| [Sciences](controle-sciences.md) | 233 | Obtenir le référentiel des 19 appuis mathématiques GC2 et vérifier les situations expérimentales en classe. |
| [Lettres et disciplines générales](controle-lettres.md) | 225 | Évaluer les productions libres, les prestations physiques et orales. |
| [Spécialités techniques](controle-technique.md) | 134 | Obtenir les référentiels disciplinaires par série et par année. Vérifier la [nomenclature GC2](gc2-verification.md). |
| Informatique | 7 | Les 14 réponses portent sur les réseaux, le Web, les présentations et le binaire. La question sur le rôle du serveur précise désormais la requête du client. Obtenir le programme de troisième applicable. |

## Reproduire le contrôle

- Lancer `python content/dpfc/check_pdfs.py DOSSIER` pour comparer les 19 PDF numérotés aux empreintes enregistrées.
- Exécuter `python ops/audit_catalogue.py > controle.csv` pour vérifier versions, ordre, discipline, niveau, pagination et portée. Le contrôle de cohérence utilise les correspondances éditoriales existantes. Il ne déduit pas la qualité pédagogique d’une URL.
- Lancer `python -m unittest test_audit_catalogue content.test_controle_sciences test_extension_release`. Toute correction de contenu impose de mettre à jour les empreintes puis de soumettre les versions concernées à une nouvelle relecture.

## Conditions de diffusion

L’essai local de `python ops/bench.py --users 10 --rounds 4 --lessons 599` sur PostgreSQL 16.2 a donné 160 réponses HTTP 200 sur 160 requêtes mesurées, avec un 95e centile de 702 ms, hors création des comptes et déconnexion. Le banc utilise des identités et autorisations factices dans un schéma jetable. Les quotas de production, les débits mobiles, les pointes nationales et la restauration sur infrastructure hébergée restent à qualifier. Voir aussi [l’audit](audit.md), les [essais physiques](appareils.md) et la [configuration marchande](billing.md).
