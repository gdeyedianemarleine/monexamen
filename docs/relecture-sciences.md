# Relecture technique des révisions et ateliers scientifiques

Cette relecture porte sur quatre fichiers sources de MISSION BEPC & BAC. Les correspondances ont été vérifiées avec les tableaux de progression DPFC 2026–2027 et l’index [progression.json](../content/dpfc/progression.json). Les pages indiquées sont celles des fichiers PDF. Les références et leurs liens figurent dans [sources.csv](../content/dpfc/sources.csv).

| Discipline | Source et pages vérifiées | Révisions | Ateliers ajoutés |
| --- | --- | ---: | ---: |
| Mathématiques | D16, 3e p. 5, A1 p. 13, A2 p. 14, C p. 15–16, D p. 17 | 47 | 12 |
| Physique-chimie | D18, 3e p. 4, C p. 10, D p. 11 | 18 | 8 |
| Sciences de la vie et de la Terre | D19, 3e p. 5, A p. 12, C p. 13, D p. 14 | 19 | 10 |
| **Total** | | **84** | **30** |

Les sources relues sont [maths.txt](../content/revisions/maths.txt), [sciences.txt](../content/revisions/sciences.txt) et les deux recueils [sciences](../content/additions/sciences.txt) et [sciences2](../content/additions/sciences2.txt). Les ateliers historiques numérotés et les simulateurs ne font pas partie de ce contrôle.

## Constats et corrections

- **Séries.** La page 13 de D19 porte sur les gisements pétrolifères en Terminale C. La révision D19-P13-05 traitait d’une teneur en métal dans un minerai. Elle porte désormais sur le volume récupérable dans un gisement pétrolier fictif. Le calcul donne 200 000 × 0,40 = 80 000 m³. Les gisements miniers relèvent de la page 14 en Terminale D.
- **Rattachement scolaire.** Les ateliers supplémentaires utilisent les mêmes libellés de classe que l’index. La progression de SVT p. 12 indique une Terminale A commune. La distinction entre A1 et A2 est explicite en mathématiques. Aucune attribution de physique-chimie aux séries A ne ressort des pages de Terminale de D18.
- **Physique-chimie.** La révision D18-P11-04 précise que le bilan nucléaire conserve la somme des charges électriques et celle des nombres de masse. La mention erronée de noyau fictif a été retirée. En électromagnétisme, l’angle de la force de Laplace est défini par le sens du courant et le champ.
- **Évaluations.** Le lecteur présente la question avant l’exemple. Plusieurs énoncés renvoyaient à des valeurs ou à une figure encore invisibles. Les données utiles ont été intégrées aux questions. En SVT, deux QCM demandaient la même définition d’un récepteur. La révision D19-P13-04 vérifie désormais le sens de propagation du signal. Une réponse imposant la saisie de la ligature œ a été remplacée par un calcul de variation de fréquence.
- **Interprétation des observations.** Les exercices sur l’écoulement précisent les conditions nécessaires à une comparaison de perméabilité et distinguent l’eau retenue à un instant donné de la capacité de rétention finale.

## Vérifications réalisées

1. Contrôle des 84 identifiants D16, D18 et D19, sans omission ni doublon. Chaque ligne de révision contient neuf champs renseignés et trois propositions distinctes.
2. Vérification des 30 ateliers par discipline, examen, page et série. Contrôle du format par le constructeur de leçons et le validateur serveur.
3. Assemblage en mémoire avec `content.extension.assemble`. Les 114 formulations de QCM sont distinctes. Pour chaque QCM, la réponse désignée après mélange correspond à la réponse de la source. Les 30 réponses aux questions à compléter sont également conservées.
4. Relecture des calculs et des corrections. Un contrôle numérique indépendant en Python a comparé 39 résultats réels et deux quotients complexes avec les réponses des révisions. Par exemple, le circuit RLC de D18-P10-03 absorbe 8²/40 = 1,6 W à la résonance. En D16-P17-02, la probabilité conditionnelle est 0,02/0,08 = 25 %. Ces contrôles numériques ont été exécutés ponctuellement.

Pour contrôler de nouveau le rattachement des révisions et les réponses après mélange, lancer depuis la racine du dépôt la commande suivante. Elle travaille en mémoire.

```bash
python -B - <<'PY'
import json
from pathlib import Path
from content.build import collect
from content.extension import assemble
from server import validate

base = Path('content')
groups = json.loads((base / 'dpfc/progression.json').read_text())
expected = {g['id'] for g in groups if g['source'] in {'D16', 'D18', 'D19'}}
docs = collect()
assemble(docs)
by_title = {d['title']: d for d in docs}
seen = set()
for name in ('maths', 'sciences'):
    for line in (base / 'revisions' / (name + '.txt')).read_text().splitlines():
        key, title, course, example, question, correct, a, b, feedback = line.split('|')
        assert key not in seen and len({correct, a, b}) == 3
        seen.add(key)
        doc = by_title['Révision · ' + title]
        validate(doc)
        quiz = next(item['data'] for item in doc['blocks'] if item['type'] == 'choice')
        assert quiz['text'] == question and quiz['options'][quiz['answer']] == correct
assert seen == expected
print(len(seen), 'révisions contrôlées')
PY
```

## Réserves avant diffusion

Les groupes de l’index sont des regroupements éditoriaux. Une capsule peut n’exercer qu’une partie de leurs objectifs. Par exemple D19-P13-05 traite du pétrole et ne constitue pas un cours complet sur la fertilité du sol. La présence de chaque identifiant ne suffit donc pas à établir la couverture intégrale d’un programme.

Le balisage mathématique reste en texte Unicode. Il faut vérifier sur les appareils cibles les exposants, les vecteurs et les caractères spéciaux, ainsi que leur lecture vocale. Les réponses brèves restent sensibles aux variantes typographiques. Les exemples fictifs de santé et de géologie ne sont ni des données cliniques ni des relevés de terrain. Une relecture indépendante par des enseignants des séries concernées doit encore confirmer le niveau, la terminologie locale et les choix didactiques avant publication. Aucune homologation officielle n’est revendiquée.
