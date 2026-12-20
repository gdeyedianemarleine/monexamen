"""Révision ciblée des ateliers. Les clés et les titres restent stables.

Le tirage initial des variantes proposait systématiquement le nombre attendu,
ce nombre plus un, puis son double plus un. Le minimum donnait ainsi la réponse
sans calcul. Les variantes ci-dessous testent des erreurs propres à la notion.
"""
from copy import deepcopy
import re

def _replace(q, g, correct, wrong, answer, reason, prompt, correction, unit=''):
    """Vérifier indépendamment les clés avant de modifier un modèle connu."""
    def display(value):
        return f'{value} {unit}'.strip()

    pos = q['answer']
    if q['options'][pos] != display(correct) or g['answer'] != str(answer):
        raise ValueError(f"Valeurs du modèle à revoir : {q['text']}")
    options = list(map(display, wrong))
    options.insert(pos, display(correct))
    if len(set(options)) != 3:
        raise ValueError('Choix indiscernables')
    q.update(options=options, feedback=reason)
    g.update(text=prompt, feedback=correction)


def _numerical(title, q, g):
    topic, mark, detail = title.partition(' · ')
    if not mark:
        return
    value = re.search(r'[0-9]+', detail)
    if not value:
        return
    n = int(value[0])
    if topic == 'Optique':
        old = q['options'][q['answer']]
        if old not in (str(n), f'1/{n} m') or g['answer'] != '4':
            raise ValueError('Vérifier le modèle de lentille')
        q['text'] = f'Une lentille mince convergente a une vergence de +{n} dioptries dans l’air. Quelle est sa distance focale ?'
        q['options'][q['answer']] = f'1/{n} m'
        _replace(q, g, f'1/{n}', (f'−1/{n}', n), 4,
                 f'La vergence en dioptries est l’inverse de la distance focale en mètres. Pour cette lentille convergente, la distance vaut donc +1/{n} m.',
                 'Une lentille convergente a une distance focale de 25 cm. Quelle est sa vergence en dioptries ?',
                 '25 cm correspondent à 0,25 m. Le calcul donne 1 ÷ 0,25 = 4 dioptries.', 'm')
    elif topic == 'Pesanteur':
        q['text'] = f'Quelle est la valeur du poids d’un colis de masse {n} kg si g = 10 N/kg ?'
        _replace(q, g, 10*n, (n, 100*n), 2*n,
                 f'P = m × g = {n} kg × 10 N/kg = {10*n} N. La masse en kilogrammes et la force en newtons sont deux grandeurs différentes.',
                 f'Pour g = 10 N/kg, un poids de {20*n} N correspond à ____ kg.',
                 f'Isoler la masse donne m = P/g = {20*n} ÷ 10 = {2*n} kg.', 'N')
    elif topic == 'Dilution':
        _replace(q, g, '1 unité', ('0 unité', '2 unités'), 7,
                 f'Le pH final est {n+1}. La variation est la différence entre les deux lectures, soit {n+1} − {n} = 1 unité.',
                 'À 25 °C, une solution aqueuse neutre a un pH de ____.',
                 'À 25 °C, le pH de neutralité de l’eau vaut environ 7. En dessous de cette valeur la solution est acide.',
                 '')
    elif topic == 'Distributivité':
        _replace(q, g, 3*n, (3, n + 3), 5,
                 f'Le facteur {n} multiplie les deux termes. On obtient {n}x + {3*n}. Le terme indépendant de x est donc {3*n}.',
                 f'Complète {n}x + {5*n} = {n}(x + ____).',
                 f'Le facteur commun est {n}. Pour retrouver le second terme dans la parenthèse, on divise {5*n} par {n}, ce qui donne 5.')
    elif topic == 'Vitesse':
        speed = n // 3
        _replace(q, g, speed, (n, 3*n), 8*speed,
                 f'La vitesse moyenne est la distance totale divisée par la durée totale. Ici, {n} m ÷ 3 s = {speed} m/s.',
                 f'Un mobile roule à vitesse constante de {speed} m/s pendant 8 s. Il parcourt ____ m.',
                 f'À chaque seconde, le mobile avance de {speed} m. En 8 s, la distance vaut {speed} × 8 = {8*speed} m.', 'm/s')
    elif topic == 'Énergie électrique':
        _replace(q, g, 5*n, (n, n+5), 7,
                 f'Chaque seconde, la lampe consomme {n} J puisque 1 W = 1 J/s. Pendant 5 s, elle consomme {n} × 5 = {5*n} J.',
                 f'Pour consommer {7*n} J à puissance constante de {n} W, une lampe doit fonctionner ____ s.',
                 f'On isole la durée dans E = P × t. On trouve t = E/P = {7*n} ÷ {n} = 7 s.', 'J')
    elif topic == 'Lumière':
        q['text'] = f'Dans le vide, prends c = 300 m/µs. Quelle distance la lumière parcourt-elle en {n} µs avec cette approximation ?'
        _replace(q, g, 300*n, (150*n, 600*n), 150*n,
                 f'La distance parcourue est c × t = 300 × {n} = {300*n} m. Le calcul porte sur la totalité du trajet.',
                 f'Un éclair lumineux revient à sa source après réflexion sur un miroir fixe. Avec un aller-retour de {n} µs à 300 m/µs, le miroir est à ____ m.',
                 f'Les deux trajets ont la même longueur. La distance au miroir vaut donc 300 × {n} ÷ 2 = {150*n} m.', 'm')
    elif topic == 'Volume':
        _replace(q, g, 4, ('0,25', 4*n), 8*n,
                 f'La masse par unité de volume est ρ = m/V = {4*n} g ÷ {n} cm³ = 4 g/cm³. Le calcul inverse donnerait un volume par gramme.',
                 f'Un bloc homogène de volume {2*n} cm³ et de masse volumique 4 g/cm³ a une masse de ____ g.',
                 f'Chaque centimètre cube a une masse de 4 g. La masse totale est donc 4 × {2*n} = {8*n} g.', 'g/cm³')
    elif topic == 'Bobine':
        _replace(q, g, 2*n, (n, 4*n), 8*n,
                 f'On élève seulement le courant au carré. E = L × I²/2 = {n} × 2² ÷ 2 = {2*n} mJ avec L en mH.',
                 f'Pour une bobine idéale de {n} mH traversée par un courant de 4 A, l’énergie magnétique vaut ____ mJ.',
                 f'E = {n} × 4² ÷ 2 = {8*n} mJ. À inductance constante, doubler le courant multiplie l’énergie par quatre.', 'mJ')
    elif topic == 'Circuit':
        _replace(q, g, 2*n, (n, 3*n), 3*n,
                 f'Les deux dipôles sont en série. On additionne leurs résistances, soit {n} Ω + {n} Ω = {2*n} Ω.',
                 f'Trois résistances de {n} Ω chacune sont en série. Leur résistance équivalente vaut ____ Ω.',
                 f'Chaque dipôle ajoute {n} Ω. La somme vaut 3 × {n} = {3*n} Ω.', 'Ω')
    elif topic == 'Dénombrement':
        _replace(q, g, 3*n, (2*n, 2*n*n), n-1,
                 f'Une boule est soit rouge, soit bleue. Les effectifs s’additionnent, soit {n} + {2*n} = {3*n} boules. Multiplier compterait des paires.',
                 f'Une urne contient {n} boules rouges et {2*n} bleues. Après avoir retiré une rouge sans la remettre, il reste ____ boules rouges.',
                 f'Le nombre de rouges diminue de un et celui des bleues reste inchangé. Il reste {n} − 1 = {n-1} rouges sur {3*n-1} boules.')
    elif topic == 'Pythagore':
        length, diag = n*4//3, n*5//3
        _replace(q, g, diag, (n+length, length), 2*diag,
                 f'La diagonale est l’hypoténuse. Son carré vaut {n}² + {length}² = {diag**2}. On retient la racine positive, soit {diag} cm.',
                 f'Un rectangle mesure {n} cm sur {length} cm. Si les deux dimensions doublent, sa nouvelle diagonale vaut ____ cm.',
                 f'La diagonale initiale mesure √({n}² + {length}²) = {diag} cm. L’agrandissement de rapport 2 donne {2*diag} cm.', 'cm')
    elif topic == 'Limite':
        _replace(q, g, n+1, (n, n-1), n,
                 f'En remplaçant x par 1, on trouve {n} + 1/1 = {n+1}. Cette valeur en un point se distingue de la limite à l’infini.',
                 f'Lorsque x tend vers +∞, {n} + 1/x tend vers ____.',
                 f'Le terme 1/x se rapproche de zéro. La somme tend donc vers {n} + 0 = {n}.')
    elif topic == 'Noyaux':
        q['text'] = f'Un échantillon contient initialement {n} mg d’un radionucléide. Quelle masse moyenne de ce radionucléide reste après une demi-vie ?'
        _replace(q, g, n//2, (n, n//4), n//4,
                 f'Après une demi-vie, la masse moyenne du radionucléide initial vaut {n} ÷ 2 = {n//2} mg. Les produits de désintégration ne sont pas comptés.',
                 f'Sur {n} mg initiaux d’un radionucléide, il en reste en moyenne ____ mg après deux demi-vies.',
                 f'La seconde division par deux porte sur la quantité restante, soit {n//2} ÷ 2 = {n//4} mg.', 'mg')
    elif topic == 'Intégrateur':
        _replace(q, g, 2*n, (n, n+2), 3,
                 f'La pente représente une variation par seconde. En 2 s, la tension varie donc de {n} × 2 = {2*n} V hors saturation.',
                 f'À pente constante de {n} V/s sans saturation, une hausse de {3*n} V prend ____ s.',
                 f'On divise la hausse par la pente pour retrouver la durée, soit {3*n} ÷ {n} = 3 s.', 'V')


# Chaque question est aussi utilisable dans une évaluation sans la carte.
# Une chaîne vide laisse l’énoncé ou la justification d’origine en place.
_PROMPTS = {
    'Lire une équation horaire': (
        'Un mobile a pour position x(t) = 3t² − 4t en mètres, avec t en secondes. À quel instant change-t-il de sens ?',
        'La vitesse v(t) = 6t − 4 est négative avant t = 4/6 = 2/3 s puis positive après cet instant. Ce changement de signe établit le changement de sens.',
        'Pour x(t) = 3t² − 4t en mètres, avec t en secondes, donne la vitesse algébrique à t = 2 s en m/s.', ''),
    'Prévoir le mouvement d’un mobile': (
        'Dans un référentiel galiléen, les forces extérieures sur un mobile en mouvement de masse constante se compensent durablement. Que fait son centre d’inertie ?',
        'La résultante reste nulle, donc l’accélération aussi. La vitesse conserve sa direction, son sens et sa norme initiale non nulle.', '', ''),
    'Prédire l’attraction gravitationnelle': (
        'À masses constantes, la distance entre deux masses ponctuelles triple. Par quel nombre diviser la force gravitationnelle ?',
        'Le facteur 1/d² devient 1/(3d)², soit 1/(9d²). La force initiale est donc divisée par neuf.', '', ''),
    'Orienter une force magnétique': (
        '', 'Le travail de la force magnétique est nul car elle est perpendiculaire à la vitesse. L’énergie cinétique et la norme de la vitesse restent constantes, même si la direction varie.',
        'Une charge de 2 µC se déplace à 3 m/s perpendiculairement à un champ magnétique de 1 T. Donne la norme de la force magnétique en µN.', ''),
    'Comprendre l’auto-induction': (
        'Quelle tension mesure-t-on aux bornes d’une bobine idéale lorsque le courant reste constant ?',
        'Pour un courant constant, di/dt = 0. La tension L × di/dt est donc nulle, même pour une intensité non nulle.',
        'En convention récepteur, une bobine idéale de 0,5 H est traversée par un courant de pente +8 A/s. Donne la tension en V.', ''),
    'Calculer la puissance active': (
        '', 'À la résonance, les réactances de la bobine et du condensateur se compensent. Le circuit série se comporte comme une résistance. Le déphasage est nul et cos 0 = 1.',
        'En régime sinusoïdal, U efficace vaut 200 V, I efficace vaut 3 A et cos φ = 0,5. Donne la puissance active en W.', ''),
    'Relier couleur et énergie': (
        'Dans le vide, quel photon est le plus énergétique ?',
        'En combinant E = hf et f = c/λ, on obtient E = hc/λ. Parmi les trois longueurs d’onde, 400 nm est la plus petite et donne la plus grande énergie.', '', ''),
    'Équilibrer une réaction nucléaire': (
        'Un noyau de nombre de masse A = 238 émet une particule alpha. Quel est le nombre de masse du noyau fils ?',
        'Une particule alpha emporte deux protons et deux neutrons. La conservation du nombre de nucléons donne A = 238 − 4 = 234.', '',
        'La particule alpha emporte deux protons. Le nombre de charge du noyau restant vaut donc 92 − 2 = 90.'),
    'Reconnaître les fonctions organiques': (
        'Quels produits obtient-on par estérification de l’éthanol et de l’acide éthanoïque ?',
        'Le groupe carboxyle et le groupe hydroxyle réagissent. Le bilan est CH₃COOH + CH₃CH₂OH ⇌ CH₃COOCH₂CH₃ + H₂O. Les produits sont un ester et de l’eau.',
        'Combien d’atomes de carbone contient une molécule de l’ester issu de l’éthanol et de l’acide éthanoïque ?', ''),
    'Vitesse constante, accélération non nulle': (
        'Lors d’un mouvement circulaire uniforme, vers où pointe le vecteur accélération ?', '',
        'Pour un mouvement circulaire uniforme de vitesse 6 m/s et de rayon 3 m, donne la norme de l’accélération en m/s².', ''),
    'Prévoir une asymptote horizontale': (
        'Quelle droite est asymptote à la courbe de f(x) = (3x² + 2)/(x² + 1) en +∞ ?',
        'En divisant par x², on obtient (3 + 2/x²)/(1 + 1/x²). Les termes en 1/x² tendent vers 0. La limite vaut 3, donc la droite horizontale a pour équation y = 3.', '', ''),
    'Combler un point manquant par continuité': (
        'Pourquoi faut-il exclure 2 du domaine de (x² − 4)/(x − 2) ?', '', '', ''),
    'Calculer la pente d’une tangente': (
        '', '', 'Pour g(x) = 3x² + 5, calcule la pente de la tangente à sa courbe en x = 4.', ''),
    'Passer d’une primitive à une intégrale': (
        'Laquelle de ces fonctions est une primitive de x ↦ 2x sur ℝ ?', '', '',
        'Avec la primitive F(x) = x², on obtient F(5) − F(2) = 25 − 4 = 21. Ajouter une même constante aux deux valeurs ne change pas la différence.'),
    'Choisir le bon dénominateur après un tirage': (
        'Un sac contient 4 billes noires et 6 blanches. On en tire deux au hasard, sans remise, avec équiprobabilité à chaque tirage. Sachant que la première est noire, quelle est la probabilité que la deuxième soit noire ?',
        'La bille noire retirée réduit les deux effectifs. Il reste 4 − 1 = 3 noires sur 10 − 1 = 9 billes, donc la probabilité est 3/9.',
        'Un sac contient 4 billes noires et 6 blanches. Après deux noires tirées sans remise, combien de billes restent dans le sac ?', ''),
    'Compter les succès indépendants': (
        'On lance deux fois une pièce équilibrée de façon indépendante. Quelle est la probabilité d’obtenir au moins une fois pile ?',
        'Les quatre résultats PP, PF, FP et FF sont équiprobables. Seul FF ne contient aucun pile. La probabilité cherchée est 1 − 1/4 = 3/4.',
        'Pour trois lancers d’une pièce, combien de suites de résultats comportent exactement un côté pile ?', ''),
    'Placer le barycentre de deux points': (
        'Sur un axe, G est le barycentre de A d’abscisse 0 affecté du coefficient 1 et de B d’abscisse 8 affecté du coefficient 3. Lequel des deux points est le plus proche de G ?',
        'Le calcul donne (1 × 0 + 3 × 8)/(1 + 3) = 6. La distance de G à B est 8 − 6 = 2, tandis que la distance de G à A est 6.',
        'Sur un axe, A et B ont pour abscisses 0 et 8. Quelle est l’abscisse de leur barycentre si chaque coefficient vaut 1 ?', ''),
    'Reconnaître une croissance géométrique': (
        'Une production annuelle augmente de 10 % chaque année. Quelle relation relie les quantités successives ?',
        'La nouvelle quantité est la somme de la précédente et de 10 % de celle-ci. Le facteur de multiplication vaut 1 + 0,10 = 1,10.',
        'Une production de 100 unités augmente de 10 % chaque année. Combien d’unités obtient-on après deux hausses ?', ''),
    'Trois boules, deux modes de tirage': (
        'On tire successivement trois boules parmi 12 boules distinctes, sans remise. Combien de tirages ordonnés différents peut-on obtenir ?',
        'Après chaque tirage, une boule de moins reste disponible. Les trois choix successifs donnent 12 × 11 × 10 = 1 320 possibilités.',
        'Combien de groupes de trois boules distinctes peut-on former parmi 12 si on ignore l’ordre ?',
        'Chaque groupe apparaît dans 3 × 2 × 1 = 6 ordres. Le nombre de groupes est donc (12 × 11 × 10) ÷ 6 = 220.'),
    'Comparer deux remises successives': (
        'Un article à 10 000 F bénéficie de deux remises successives de 20 % puis de 10 %. Quel est son prix final ?',
        'La première remise ramène le prix à 10 000 × 0,80 = 8 000 F. La seconde porte sur ces 8 000 F. Le prix final vaut 8 000 × 0,90 = 7 200 F.',
        'Deux remises de 20 % puis 10 % font passer un prix de 10 000 F à 7 200 F. La baisse totale est de ____ %.', ''),
    'Lire une balance commerciale': (
        '', '', 'Un pays exporte pour 48 milliards et importe pour 60 milliards sur la même période. Les exportations couvrent ____ % des importations.',
        'Le taux de couverture compare les exportations aux importations. Il vaut 48 ÷ 60 × 100 = 80 %.'),
    'Accepter ou rejeter une pièce': (
        'Pour une cote nominale de 30 mm avec une tolérance de ±0,2 mm, quelle mesure est hors tolérance ?',
        'Les bornes sont 30 − 0,2 = 29,8 mm et 30 + 0,2 = 30,2 mm, incluses. Seule la mesure 30,21 mm dépasse la limite haute, de 0,01 mm.', '', ''),
    'Estimer les pertes d’une machine': (
        'Une machine reçoit 500 J et fournit 375 J utiles. Quel est son rendement ?',
        'Le rendement compare l’énergie utile à l’énergie reçue. On trouve 375 ÷ 500 = 0,75, soit 75 %. Les 25 % restants correspondent aux pertes.',
        'À 75 % de rendement, 800 J reçus donnent ____ J utiles.', ''),
    'Déplacer le point d’application d’une force': (
        'Dans le plan de rotation, une force de 40 N est perpendiculaire à un levier de 25 cm au bout duquel elle agit. Quelle est la valeur absolue du moment autour du pivot situé à l’autre bout ?', '',
        'Avec un bras de levier de 50 cm, une force de ____ N produit un moment de 10 N·m en valeur absolue.', ''),
    'Vitesse de deux roues dentées': (
        'Une roue de 20 dents tourne à 900 tr/min et entraîne une roue de 60 dents. À quelle vitesse tourne la grande roue ?',
        'Un tour de la petite roue entraîne 20 dents sur les 60 de la grande, soit un tiers de tour. On obtient 900 × 20 ÷ 60 = 300 tr/min.',
        'En deux minutes à vitesse constante de 300 tr/min, une roue fait ____ tours.', ''),
    'Prévoir la sortie d’un pont diviseur': (
        'Un pont diviseur sans charge reçoit 12 V. Les résistances haute et basse valent respectivement 2 kΩ et 1 kΩ. Quelle tension mesure-t-on aux bornes de la résistance basse ?', '',
        'Pour un pont sans charge de 2 kΩ en haut et 1 kΩ en bas, alimenté sous 9 V, la tension aux bornes de la résistance basse vaut ____ V.',
        'La résistance basse représente 1/(2 + 1) du total. Elle reçoit donc 9 × 1/3 = 3 V.'),
    'Lire un signal périodique': (
        '', '', 'Durant 50 ms, un signal de période 5 ms réalise ____ périodes.', ''),
    'Énergie consommée pendant un cycle': (
        '', '', 'Une pompe consomme 3 kWh par cycle. Pour cinq cycles identiques, elle consomme ____ kWh.', ''),
    'Lire les dimensions d’un plan': (
        'À l’échelle 1/50, un mur mesure 8 cm sur le plan. Quelle est sa longueur réelle ?', '',
        'À l’échelle 1/50, un mur réel de 6 m mesure ____ cm sur le plan.', ''),
    'Calculer le volume d’une dalle': (
        '', '', 'Une dalle pleine de 10 m sur 6 m et de 20 cm d’épaisseur a un volume de ____ m³.',
        'La surface vaut 10 × 6 = 60 m². Après conversion de 20 cm en 0,20 m, le volume vaut 60 × 0,20 = 12 m³.'),
    'Planifier un traitement de dossiers': (
        'À cadence constante de 12 dossiers en 30 minutes, combien de temps faut-il pour traiter 60 dossiers sans interruption ?',
        'Une heure contient deux demi-heures. À 2 × 12 = 24 dossiers par heure, il faut 60 ÷ 24 = 2,5 h, soit 2 h 30.',
        'Un agent traite 12 dossiers toutes les 30 minutes. Après 90 minutes, il reste ____ dossiers sur les 60 de départ.',
        'Trois demi-heures permettent de traiter 3 × 12 = 36 dossiers. Il en reste donc 60 − 36 = 24.'),
    'Établir le net commercial': (
        'Quel est le net commercial sur un montant brut de 80 000 F avec une seule remise de 5 % ?', '',
        'Sur un montant brut de 120 000 F avec une seule remise de 5 %, le net commercial est de ____ F. Écris les chiffres sans espace.', ''),
    'Contrôler la caisse en fin de journée': (
        '', '', 'La caisse devrait contenir 65 000 F. Le comptage physique donne 64 500 F. Le montant manquant est de ____ F.', ''),
    'Calculer une moyenne pondérée': (
        '', 'Le total vaut 3 × 500 + 2 × 1 000 = 3 500 F. Les cinq articles coûtent donc en moyenne 3 500 ÷ 5 = 700 F.',
        'Cinq articles coûtent en moyenne 700 F. Après ajout de deux articles à 700 F chacun, le prix moyen reste de ____ F.', ''),
}


def fix(row):
    """Retourne la ligne d’origine si elle est hors périmètre ou déjà relue."""
    doc = row['content']
    title = doc['title']
    if (doc.get('source') != 'Atelier MISSION'
            or doc['level'] == 'BEPC' and title.partition(' · ')[0] in ('Bobine', 'Limite')
            ):
        return row
    edited = deepcopy(doc)
    blocks = {b['type']: b['data'] for b in edited['blocks']}
    q, g = blocks['choice'], blocks['gap']
    _numerical(title, q, g)
    if title in _PROMPTS:
        prompt, feedback, gap, why = _PROMPTS[title]
        q.update(text=prompt or q['text'], feedback=feedback or q['feedback'])
        g.update(text=gap or g['text'], feedback=why or g['feedback'])
    if title == 'Équilibrer une réaction nucléaire':
        blocks['card']['answer'] = 'Une particule alpha contient deux protons et deux neutrons. Le nombre de masse A diminue de 4 et le nombre de charge Z de 2.'
    if title == 'Lire les dimensions d’un plan':
        blocks['card']['text'] = 'À l’échelle 1/50, quelle longueur réelle représente 1 cm sur le plan ?'
    if title.startswith('Conversions de '):
        source, target = title.removeprefix('Conversions de ').split(' en ')
        factor = 10 if source == 'cm' else 1000
        correct = int(q['options'][q['answer']])
        origin = int(g['answer'])
        if q['text'] == f'Combien valent {correct//factor} {source} en {target} ?':
            q['feedback'] = (f'Une unité de départ vaut {factor} unités d’arrivée. '
                             f'On multiplie donc {correct//factor} par {factor} pour obtenir {correct} {target}.')
            g['feedback'] = (f'Pour revenir aux {source}, regroupe les {target} par paquets de {factor}. '
                             f'On obtient {origin*factor} ÷ {factor} = {origin} {source}.')
    if edited == doc:
        return row
    edited['skill'] = q['text']
    return dict(row, version=row['version'] + 1, content=edited)
