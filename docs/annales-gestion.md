# Annales de terminale G1 et G2

Dans **Explorer → Documents de classe**, choisir Terminale et la série, puis rechercher l’année. Le filtre Annale affiche les sujets et le filtre Corrigé distingue les solutions MISSION des scans. Les pièces communes à G1 et G2 apparaissent sous les deux filtres. Les sujets sont aussi accessibles dans les annales en ligne.

Les [13 sujets et 7 barèmes retrouvés](archives-g.md) proviennent d’un diffuseur tiers. La série et l’année s’appuient sur l’en-tête. Les deux barèmes de mathématiques 2026 ne comportent respectivement que 2 feuillets sur 5 pour G1 et 5 sur 7 pour G2. Huit corrigés pédagogiques originaux complètent les cinq barèmes non signalés comme partiels. Les corrections MISSION ne proviennent pas de la DECO. La pagination du lecteur peut différer du PDF source après extraction des pages pertinentes ou remise en ordre.

| Matière | Sessions et séries | Solutions MISSION |
|---|---|---|
| Mathématiques | G1 en 2024 et 2026, G2 en 2019, 2020, 2021, 2022, 2024 et 2026 | [G1 2026](../content/corrige_g1_2026.md), [G2 2019](../content/corrige_g2_2019.md), [2020](../content/corrige_g2_2020.md), [2026](../content/corrige_g2_2026.md) |
| Économie et droit | G1 et G2 en 2013 et 2026 | [2026](../content/corrige_eco_g_2026.md) |
| Étude de cas | G1 en 2011 | [2011](../content/corrige_g1_2011.md) |
| Connaissance du monde contemporain | G1 et G2 en 2010 et 2011 | [2010](../content/corrige_cmc_2010.md), [2011](../content/corrige_cmc_2011.md) |

L’extension ajoute 18 cas interactifs et 36 questions corrigées. Quatre cas portent sur le secrétariat, quatre sur la comptabilité, quatre sur les mathématiques transversales du filtre GC2 et six sur B, F et F1 à F4. Les neuf cahiers initiaux restent inchangés. Le catalogue atteint 599 activités. Les [annuaires ministériels](gc2-annuaires.md) et la [recherche sur les portails](recherche-g.md) ne confirment pas l’équivalence de GC2 avec G2. Aucun reclassement n’a été effectué. Il reste à confirmer les progressions annuelles techniques auprès de l’autorité compétente.

## Reproduire la publication

Préparer les PDF recensés dans `content/g_archives.json` sous leur nom numérique dans un répertoire privé. Sur une nouvelle sortie de `ops/stage_vercel.py` incluant les neuf cahiers, exécuter ces commandes avec Pandoc, Playwright, Chromium et PyMuPDF installés.

```sh
python ops/print_g.py solutions
python ops/register_g.py sortie/public sources-privees solutions
```

Le script vérifie les empreintes des scans et ajoute au dossier de publication les images, les deux index et le catalogue des épreuves. Les fichiers PDF tiers restent hors du dépôt. La [recette des 150 parcours](qa-campus.md) ne remplace ni les essais sur appareils ni la validation pédagogique. La configuration du [connecteur GeniusPay](billing.md) est séparée de l’autorisation de vente.
