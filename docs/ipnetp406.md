# Accès public aux ressources de l’IPNETP

Contrôle du 20 décembre 2026 depuis l’environnement cloud, par requêtes GET anonymes. L’objectif était de retrouver des programmes de terminale E, F1, F2, F3, F4 et GC2 qui précisent les compétences attendues.

| Page demandée | Réponse observée |
|---|---|
| [Accueil Moodle](https://ipnetpmoodle.com/) | HTTP 406 |
| [Catalogue des cours](https://ipnetpmoodle.com/course/index.php) | HTTP 406 |
| [Catégorie 885, adresse HTTP communiquée](http://ipnetpmoodle.com/course/index.php?categoryid=885) | HTTP 406 |
| [Catégorie 885, HTTPS](https://ipnetpmoodle.com/course/index.php?categoryid=885) | HTTP 406 |
| [Site de l’IPNETP](https://www.ipnetp.ci/) et [domaine sans www](https://ipnetp.ci/) | HTTP 406 |

La réponse commune est une page « Error 406 - Not Acceptable » de 300 octets qui évoque un possible blocage par ModSecurity. Elle ne livre ni le nom de la catégorie 885 ni les liens vers des catégories filles. Ce constat est limité à l’accès depuis cet environnement. Il ne permet de conclure ni à la disparition des ressources ni à l’obligation de posséder un compte.

## Vérifications auprès du ministère

Les pages suivantes ont répondu en HTTP 200.

- Le [portail du METFPA](https://formation-professionnelle.gouv.ci/) renvoie vers le domaine institutionnel de l’IPNETP.
- La [présentation de l’enseignement technique](https://formation-professionnelle.gouv.ci/?page_id=115) renvoie au document [Filières de formation et conditions d’accès](https://drive.google.com/file/d/1KjJNHfJCwJqR-e8xhsdM_fwe0tLmtLcW/view?usp=sharing). Le titre a été vérifié dans la page de partage.
- Dans le [répertoire des établissements techniques](https://formation-professionnelle.gouv.ci/?page_id=9471), le champ `SERIE_AGREE` comprend notamment F2, F3 et F4. Aucun libellé exact GC2 n’a été relevé dans ce champ. La liste ne suffit pas à établir le programme des séries.
- Les [annuaires statistiques du ministère](https://formation-professionnelle.gouv.ci/?page_id=138) permettent de vérifier la nomenclature. Le [contrôle des spécialités](controle-technique.md) rappelle les séries mentionnées dans l’édition 2022–2023. Pour la physique-chimie, le [relevé des justificatifs](perimetre-series.md) identifie un sujet type commun C et E et en précise les limites.

Aucun document de cours ni aucune annale n’a été récupéré sur Moodle. Aucune série n’est ajoutée sur la base de ces seules vérifications. Une prochaine vérification devra relever l’intitulé de la catégorie, l’autorité éditrice, l’année, la série, la matière et la page de chaque compétence avant tout rapprochement.
