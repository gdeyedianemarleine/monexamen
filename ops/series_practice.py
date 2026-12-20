"""Original revision exercises independent of Drive, pending teacher review."""
from .workshops import block, digest
import json


def additions():
    for track,subject,title,concept,card,back,prompt,correct,b,c,feedback,exercise,answer,solution in CASES:
        key=digest('revision-013/'+track+'/'+title)[:32]
        options=[correct,b,c]
        position=int(key[:6],16)%3
        options.insert(position,options.pop(0))
        blocks=[block('text',concept),block('card',card,answer=back),
                block('choice',prompt,options=options,answer=position,feedback=feedback),
                block('gap',exercise,answer=answer,feedback=solution),
                block('summary',concept)]
        content=dict(title=title,subject=subject,skill=prompt,level='BAC',schema=1,
                     source='Atelier MISSION',blocks=blocks)
        yield dict(id=key,series=[track],version=int(digest(json.dumps(content))[:7],16),content=content)


CASES=[
('B','Économie','Comparer deux remises successives',
 'Une remise réduit la base sur laquelle sera calculée la remise suivante.',
 'Un article à 10 000 F baisse de 20 %. Quel prix sert de base à la deuxième remise ?','8 000 F, car 10 000 × 0,80 = 8 000.',
 'Le vendeur applique encore 10 % de remise. Quel est le prix final ?','7 200 F','7 000 F','8 200 F','8 000 × 0,90 = 7 200 F.',
 'La baisse totale par rapport aux 10 000 F de départ est de ____ %.','28','2 800 ÷ 10 000 × 100 = 28 %.'),
('B','Économie','Lire une balance commerciale',
 'Le solde commercial des biens se calcule en retirant les importations des exportations sur la même période.',
 'Que signifie un solde négatif ?','Les importations de biens dépassent les exportations.',
 'Un pays exporte pour 48 milliards et importe pour 60 milliards. Quel est son solde ?','−12 milliards','12 milliards','108 milliards','48 − 60 = −12. Il y a déficit.',
 'Les exportations couvrent ____ % des importations.','80','48 ÷ 60 × 100 = 80 %.'),
('F','Technologie','Accepter ou rejeter une pièce',
 'Une cote de 30 ± 0,2 mm autorise les mesures de 29,8 à 30,2 mm, bornes comprises.',
 'La cote 29,80 mm est-elle conforme ?','Oui, elle est exactement à la limite basse.',
 'Quelle mesure est hors tolérance ?','30,21 mm','29,85 mm','30,20 mm','30,21 dépasse la limite haute de 0,01 mm.',
 'Sur 80 pièces, 4 sont refusées. La proportion de pièces conformes est de ____ %.','95','76 pièces conformes sur 80 donnent 95 %.'),
('F','Physique appliquée','Estimer les pertes d’une machine',
 'Le rendement est le rapport entre l’énergie utile et l’énergie reçue. Les deux énergies doivent être dans la même unité.',
 'Une machine reçoit 500 J et fournit 375 J utiles. Quelle énergie est perdue ?','125 J, par différence.',
 'Quel est le rendement de cette machine ?','75 %','25 %','125 %','375 ÷ 500 = 0,75.',
 'Au même rendement, 800 J reçus donnent ____ J utiles.','600','800 × 0,75 = 600 J.'),
('F1','Mécanique','Déplacer le point d’application d’une force',
 'Le moment en valeur absolue est le produit de la force par la distance perpendiculaire entre son support et l’axe.',
 'Pourquoi une poignée est-elle placée loin des gonds ?','Un grand bras de levier réduit la force nécessaire pour obtenir un même moment.',
 'Une force perpendiculaire de 40 N agit à 25 cm de l’axe. Quel est le moment ?','10 N·m','1 000 N·m','160 N·m','25 cm valent 0,25 m et 40 × 0,25 = 10.',
 'Pour le même moment avec un bras de 50 cm, il faut ____ N.','20','10 ÷ 0,50 = 20 N.'),
('F1','Mécanique','Vitesse de deux roues dentées',
 'Pour deux roues dentées en prise, les vitesses de rotation sont inversement proportionnelles aux nombres de dents.',
 'Une roue de 20 dents entraîne une roue de 60 dents. Laquelle tourne le plus vite ?','La roue de 20 dents effectue trois tours pendant que l’autre en effectue un.',
 'Si la petite roue tourne à 900 tr/min, quelle est la vitesse de la grande ?','300 tr/min','2 700 tr/min','600 tr/min','900 × 20 ÷ 60 = 300 tr/min.',
 'En deux minutes à vitesse constante, la grande roue fait ____ tours.','600','300 tours par minute pendant deux minutes donnent 600 tours.'),
('F2','Électronique','Prévoir la sortie d’un pont diviseur',
 'Sans charge, la tension aux bornes de la résistance basse vaut la tension d’entrée multipliée par sa part dans la résistance totale.',
 'Avec deux résistances identiques et une entrée de 6 V, quelle est la sortie ?','3 V, soit la moitié de l’entrée.',
 'La résistance haute vaut 2 kΩ, la basse 1 kΩ et l’entrée 12 V. Quelle est la sortie ?','4 V','8 V','6 V','12 × 1 ÷ (2 + 1) = 4 V.',
 'Avec les mêmes résistances et 9 V en entrée, la sortie vaut ____ V.','3','La fraction reste égale à un tiers.'),
('F2','Électronique','Lire un signal périodique',
 'La fréquence en hertz est l’inverse de la période en secondes.',
 'Combien de secondes représentent 5 ms ?','0,005 s, car une milliseconde est un millième de seconde.',
 'Un motif se répète toutes les 5 ms. Quelle est sa fréquence ?','200 Hz','5 Hz','2 000 Hz','1 ÷ 0,005 = 200 Hz.',
 'Durant 50 ms, ce signal réalise ____ périodes.','10','50 ms ÷ 5 ms = 10.'),
('F3','Électrotechnique','Énergie consommée pendant un cycle',
 'L’énergie active consommée en kWh vaut la puissance active en kW multipliée par la durée en heures quand la puissance est constante.',
 'Combien d’heures représentent 90 minutes ?','1,5 h, soit 90 ÷ 60.',
 'Une pompe absorbe 2 kW pendant 90 minutes. Quelle énergie consomme-t-elle ?','3 kWh','180 kWh','1 kWh','2 × 1,5 = 3 kWh.',
 'Pour cinq cycles identiques, elle consomme ____ kWh.','15','5 × 3 = 15 kWh.'),
('F3','Électrotechnique','Rapport d’un transformateur idéal',
 'Le rapport des tensions efficaces secondaire et primaire est égal au rapport des nombres de spires correspondants.',
 'Que fait un secondaire avec quatre fois moins de spires ?','Il fournit une tension quatre fois plus faible.',
 'Le primaire a 600 spires et le secondaire 150. Avec 48 V au primaire, que donne le secondaire ?','12 V','192 V','24 V','48 × 150 ÷ 600 = 12 V.',
 'Avec 600 spires au primaire sous 48 V, il faut ____ spires au secondaire pour obtenir 16 V.','200','600 × 16 ÷ 48 = 200.'),
('F4','Génie civil','Lire les dimensions d’un plan',
 'À l’échelle 1/50, une longueur sur le plan représente cinquante fois cette longueur en réalité, dans la même unité.',
 'À cette échelle, que représente 1 cm ?','50 cm, soit 0,5 m.',
 'Un mur mesure 8 cm sur le plan. Quelle est sa longueur réelle ?','4 m','40 m','0,16 m','8 × 50 = 400 cm, donc 4 m.',
 'Un mur réel de 6 m mesure ____ cm sur ce plan.','12','600 cm ÷ 50 = 12 cm.'),
('F4','Génie civil','Calculer le volume d’une dalle',
 'Pour une dalle pleine rectangulaire, multiplie la longueur, la largeur et l’épaisseur exprimées en mètres.',
 'Quelle épaisseur en mètres correspond à 15 cm ?','0,15 m.',
 'Une dalle de 10 m sur 6 m fait 15 cm d’épaisseur. Quel volume géométrique obtient-on ?','9 m³','90 m³','900 m³','10 × 6 × 0,15 = 9 m³.',
 'À dimensions au sol identiques, une épaisseur de 20 cm donne ____ m³.','12','60 × 0,20 = 12 m³.'),
('G1','Gestion','Planifier un traitement de dossiers',
 'Pour estimer une durée à cadence constante, divise le nombre de dossiers par la cadence. Vérifie que les unités de temps correspondent.',
 'Un agent traite 12 dossiers en 30 minutes. Quelle est sa cadence horaire ?','24 dossiers par heure.',
 'Combien de temps cet agent met-il pour traiter 60 dossiers sans interruption ?','2 h 30','2 h 05','5 h','60 ÷ 24 = 2,5 h, soit 2 h 30.',
 'Après 90 minutes, il reste ____ dossiers sur les 60.','24','En 1,5 h, il en traite 36. Il en reste 60 − 36.'),
('G1','Gestion','Nettoyer un fichier de contacts',
 'Un doublon se vérifie avec un identifiant fiable. Deux personnes peuvent avoir le même nom.',
 'Deux lignes ont le même nom mais des identifiants différents. Peut-on en supprimer une immédiatement ?','Non. Il faut vérifier les données auprès de la source autorisée.',
 'Sur 120 lignes, six paires distinctes sont des doublons confirmés. Combien de lignes conserver ?','114','108','126','On garde une ligne par paire. On retire six lignes.',
 'Parmi les 114 lignes conservées, 9 sont incomplètes. Il reste ____ lignes complètes.','105','114 − 9 = 105.'),
('G2','Comptabilité','Établir le net commercial',
 'Le net commercial est le montant brut diminué des réductions commerciales. Les taxes ne sont pas incluses dans cet exemple.',
 'Quelle est la remise de 5 % sur 80 000 F ?','4 000 F, car 80 000 × 0,05 = 4 000.',
 'Quel est le net commercial après cette seule remise ?','76 000 F','84 000 F','75 000 F','80 000 − 4 000 = 76 000 F.',
 'Sur 120 000 F, avec la même remise, le net commercial est de ____ F.','114000','120 000 × 0,95 = 114 000 F.'),
('G2','Comptabilité','Contrôler la caisse en fin de journée',
 'Le solde théorique de caisse est égal au solde initial augmenté des encaissements et diminué des décaissements en espèces.',
 'Une vente à crédit non réglée augmente-t-elle la caisse immédiatement ?','Non. Aucun encaissement en espèces n’a eu lieu.',
 'Le fonds initial est de 30 000 F. Les entrées sont de 48 000 F et les sorties de 13 000 F. Quel solde attend-on ?','65 000 F','91 000 F','35 000 F','30 000 + 48 000 − 13 000 = 65 000 F.',
 'Le comptage physique donne 64 500 F. Le montant manquant est de ____ F.','500','65 000 − 64 500 = 500 F. Il faut rechercher la cause de l’écart.'),
('GC2','Mathématiques','Choisir un binôme sans ordre',
 'Pour former un binôme parmi n personnes distinctes, il existe n choix puis n − 1 choix. Chaque binôme est compté deux fois si l’ordre ne compte pas.',
 'Pourquoi diviser le nombre de choix successifs par deux ?','Les choix A puis B et B puis A désignent le même binôme.',
 'Combien de binômes peut-on former parmi 8 personnes ?','28','56','16','8 × 7 ÷ 2 = 28.',
 'Si une neuvième personne rejoint le groupe, le nombre total de binômes devient ____.','36','9 × 8 ÷ 2 = 36.'),
('GC2','Mathématiques','Calculer une moyenne pondérée',
 'Multiplie chaque valeur par son effectif, additionne les produits et divise par l’effectif total.',
 'Pourquoi ne pas toujours faire la moyenne simple des deux valeurs ?','Leurs effectifs peuvent être différents.',
 'Trois articles coûtent 500 F chacun et deux autres 1 000 F chacun. Quel est le prix moyen par article ?','700 F','750 F','875 F','Le total de 3 500 F est réparti sur cinq articles.',
 'En ajoutant deux articles à 700 F, le prix moyen reste de ____ F.','700','Les deux nouveaux articles coûtent chacun exactement la moyenne.'),
]


def supplement(state,pack):
    """Replace the reviewed-in-code supplement while leaving Drive ownership intact."""
    previous=set(state.get('supplement',[]))
    rows=list(additions())
    core=[k for k in state['core'] if k not in previous]
    by_id={r['id']:r for r in pack['lessons'] if r['id'] not in previous}
    keys=[r['id'] for r in rows]
    if len(set(keys))!=len(keys) or set(keys)&by_id.keys():
        raise ValueError('Atelier en double')
    state=dict(state,core=core+keys,supplement=keys)
    ordered=[by_id[k] for k in core]+rows+[by_id[k] for k in sorted(by_id.keys()-set(core))]
    return state,dict(pack,lessons=ordered)
