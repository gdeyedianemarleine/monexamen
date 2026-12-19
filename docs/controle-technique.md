# Contrôle pédagogique des spécialités techniques

## Périmètre du catalogue de 599 cours

Les générateurs produisent 153 fiches portant un filtre technique. Le contrôle de structure porte sur ces 153 fiches. La relecture des questions et des corrigés concerne les 134 fiches hors mathématiques. Les 19 appuis GC2 relèvent des mathématiques. Les sept fiches d’informatique sans code de série sont exclues du décompte.

## Rapprochement avec les références ivoiriennes

L’[annuaire statistique du METFPA 2022–2023](https://drive.google.com/file/d/1cLS7FkFy1cr_HxbLMqfM-D5hDbzRNYbO/view?usp=sharing), p. 17 du PDF, p. 16 imprimée, rubrique « Enseignement Technique », distingue en première et terminale les séries tertiaires B, G1 et G2 et les séries industrielles E, F1, F2, F3, F4 et F7. Les [annuaires du ministère](https://formation-professionnelle.gouv.ci/?page_id=138) permettent de vérifier la nomenclature pour chaque année. La [présentation ministérielle de l’enseignement technique](https://formation-professionnelle.gouv.ci/wp-content/uploads/2021/12/enseignement-technique.png) cite notamment l’électronique et le génie civil dans l’historique du lycée technique de Bouaké.

Le catalogue comporte donc des cours dédiés à **sept séries présentes dans cet annuaire**. Les deux autres entrées, F et GC2, servent de filtres transversaux. E et F7 ne disposent pas de parcours spécialisés dans ce lot. La nomenclature de 2022–2023 ne suffit pas à établir l’offre en vigueur pour une autre session.

Les [programmes et guides du secondaire de la DPFC](https://dpfc-ci.net/documents/programmes-educatifs-et-guides-dexecution/programmes-educatifs-et-guides-dexecution-du-secondaire/) et les [19 documents de progression indexés](../content/dpfc/sources.csv) ne permettent pas de vérifier chapitre par chapitre ces spécialités professionnelles. Les références de cours indiquent les ressources pédagogiques utilisées. Le statut « revision » est maintenu. Aucun pourcentage de couverture du programme national ne peut être déduit des nombres de fiches.

| Filtre | Fiches | Travail proposé | Limites à traiter avec les référentiels de spécialité |
|---|---:|---|---|
| B | 16 | Économie, indicateurs sociaux, arbitrages, externalités | Approfondir l’analyse de documents économiques ivoiriens et vérifier les méthodes de composition attendues. |
| F1 | 16 | Statique, mécanismes, efforts internes, inertie | Vérifier les exigences en dessin industriel, fabrication, cotation et analyse de systèmes. |
| F2 | 16 | Capteurs, amplification, filtrage, conversion | Compléter les activités expérimentales, les schémas et le diagnostic sur maquettes. |
| F3 | 16 | Circuits, induction, machines et bilans de puissance | Vérifier le triphasé, les protections et les épreuves pratiques. Les modèles sur papier ne permettent pas une intervention réelle. |
| F4 | 16 | Topographie, métrés, poutres, effets de l’eau | Vérifier les attentes en plans, matériaux et organisation de chantier. Aucun calcul ne vaut dimensionnement d’ouvrage. |
| G1 | 19 | Correspondance, suivi administratif, tableur et publipostage | Le sujet de 2011 demande également classement et organisation de visites. Prévoir une étude de cas complète avec livrables. |
| G2 | 19 | Comptabilité, rapprochements, valorisation, coûts et trésorerie | Vérifier les écritures et états au regard du SYSCOHADA révisé et les conventions d’évaluation ivoiriennes. |
| F | 16 | Mesures, énergie, mécanique et technologie communes | Appui transversal. Aucune équivalence automatique avec une série industrielle. |
| GC2 | 19 | Calculs et statistiques | Appui transversal. [Sigle non confirmé](gc2.md). Aucune assimilation à G2 ou F4. |

Les [épreuves contrôlées](archives-g.md) de 2013 et 2026 comportent une épreuve commune G1–G2 d’économie générale, d’économie d’entreprise et de droit. Les ateliers de gestion G1 et de comptabilité G2 ne suffisent pas à préparer les trois volets. Une épreuve datée établit une attente pour sa session, sans décrire toute la progression.

## Corrections de relecture

- **596, mécanique.** La solution du QCM sur le volant citait la première option après permutation des choix. Le calcul donne 2 000 × 0,75 = 1 500 J disponibles. La demande recevable est identifiée par sa valeur de 1 450 J, quelle que soit sa position.
- **442, comptabilité.** L’exemple porte sur les prestations réalisées et facturées aux clients. L’ancienne expression « prestations acquises » pouvait désigner des services achetés. Le résultat vaut 380 − 160 − 90 = 130 milliers de F CFA, indépendamment des encaissements.
- **Exercices autonomes.** Les questions précisent désormais les données nécessaires hors de la fiche, notamment les lots et la méthode PEPS en 448, l’angle de référence de la ferme en 546, les axes de la courbe de Lorenz en 561 et les critères de relance en 585. Les formulations de mécanique et d’électricité explicitent les hypothèses de calcul.
- **Filtre F.** Les 16 fiches portent désormais la mention « Appui transversal », y compris les douze premières.

## Vérifications reproductibles

Depuis la racine, les commandes suivantes contrôlent les calculs couverts par les tests, les cartes de rappel après permutation et la répartition du lot. Elles ne réécrivent aucun manifeste.

```sh
python3 -B -m unittest content.test_tech_b test_tech_gc test_specialites test_g_archives
python3 -B - <<'PY'
from collections import Counter
import extension_lessons, tech_lessons
from server import validate

counts = Counter()
for row in tech_lessons.collection() + extension_lessons.collection():
    if not row.get("series") or row["series"][0] not in tech_lessons.TRACKS:
        continue
    code, = row["series"]
    doc = row["content"]
    validate(doc, strict=True)
    if code in {"F", "GC2"}:
        assert "Appui transversal" in doc["source"]
    blocks = {b["type"]: b["data"] for b in doc["blocks"]}
    q, card, gap = blocks["choice"], blocks["card"], blocks["gap"]
    assert q["text"] == card["text"]
    assert len(set(q["options"])) == 3
    assert q["options"][q["answer"]] == card["answer"]
    assert q["feedback"] and gap["answer"] and gap["feedback"]
    counts[code] += 1
assert counts == {t: 19 if t in {"G1", "G2", "GC2"} else 16 for t in tech_lessons.TRACKS}
print(sum(counts.values()), counts)
PY
```

Neuf tests ciblés réussis lors de la relecture. Les contrôles de structure ne remplacent pas une validation disciplinaire par les enseignants et inspecteurs de chaque série.
