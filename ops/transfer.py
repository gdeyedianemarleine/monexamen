"""Problèmes de transfert pour les cartes recto verso des ateliers de rappel."""
from copy import deepcopy
import re


def problem(row):
    doc = row['content']
    third = doc['level'] == 'BEPC'
    family, _, detail = doc['title'].partition(' · ')
    number = re.search(r'\d+', detail)
    n = int(number[0]) if number else None
    if doc['subject'] == 'Mathématiques' and not third:
        if family == 'Trois boules, deux modes de tirage':
            return ('Probabilité d’un événement', 'Avec 4 noires, 3 blanches et 5 rouges, on tire uniformément trois boules sans remise. Quelle est la probabilité de tirer trois blanches ?',
                    'La branche blanche puis blanche puis blanche a pour probabilité (3/12) × (2/11) × (1/10) = 1/220. Un seul des 220 groupes est favorable.')
        if not n:
            return
        if family == 'Dénombrement':
            return ('Probabilité d’un événement', f'Une urne contient {n} rouges et {2*n} bleues. On tire uniformément deux fois sans remise. Calcule la probabilité de deux rouges.',
                    f'Branche rouge puis rouge de l’arbre pondéré, ({n}/{3*n}) × ({n-1}/{3*n-1}) = {n-1}/{3*(3*n-1)}. Le premier tirage retire à la fois une rouge et une boule du total.')
        if family == 'Pythagore':
            return ('Module d’un complexe', f'Un point a pour affixe z = {n} + {2*n}i dans un repère orthonormé. Quelle est sa distance à l’origine ?',
                    f'Cette distance est le module de z. Par Pythagore, |z|² = {n}² + {2*n}² = 5 × {n}². La distance vaut {n}√5.')
        if family == 'Distributivité':
            return ('Variations d’une fonction polynomiale', f'Étudie les variations de f(x) = {n}x(x − 4) sur ℝ.',
                    f'Après développement, f(x) = {n}x² − {4*n}x, puis f′(x) = {2*n}(x − 2). La dérivée est négative avant 2 et positive après. La fonction décroît puis croît. Son minimum vaut f(2) = −{4*n}.')
        return
    if doc['subject'] != 'Physique-Chimie':
        return
    if third:
        if family == 'Vitesse' and n and not n % 3:
            v = n // 3
            return ('Énergie cinétique', f'Un chariot de 2 kg roule à vitesse constante et parcourt {n} m en 3 s. Quelle est son énergie cinétique ?',
                    f'v = {n} ÷ 3 = {v} m/s. Ec = ½ × m × v² = ½ × 2 × {v}² = {v*v} J. Doubler la vitesse quadruplerait cette énergie.')
        if family in ('Conversions de cm en mm', 'Conversions de km en m', 'Lumière'):
            cm = {'Lumière': 25, 'Conversions de cm en mm': 10, 'Conversions de km en m': 20}[family]
            distance = {'Lumière': '25 cm', 'Conversions de cm en mm': '100 mm', 'Conversions de km en m': '0,0002 km'}[family]
            return ('Distance focale et vergence', f'Une lentille convergente concentre un faisceau parallèle à son axe à {distance} du centre. Quelle est sa vergence ?',
                    f'Le point de convergence est le foyer image. La distance focale vaut {cm} cm, soit {cm}/100 m. La vergence vaut +100/{cm} = +{100//cm} dioptries.')
        return
    if family in ('Mesurer une période', 'Conversions de ms en µs'):
        return ('Oscillations libres', 'Dans un circuit LC idéal, deux maxima positifs consécutifs de tension sont séparés de 4 ms. Calcule la fréquence propre. Que devient-elle si C quadruple à L constante ?',
                'T = 0,004 s donc f = 1/T = 250 Hz. Comme T = 2π√(LC), la période double et la fréquence passe à 125 Hz.')
    if family in ('Conversions de cm en mm', 'Conversions de km en m'):
        return ('Équation horaire', 'Un mobile avance à 2 m/s sur un axe orienté dans le sens du déplacement. Son abscisse initiale vaut 0,003 km. Où est-il après 4 s ?',
                'En mètres, x₀ = 3. Pour une vitesse constante, x(t) = 3 + 2t avec t en secondes. À 4 s, x = 11 m. Le déplacement seul vaut 8 m.')
    if family in ('Conversions de mA en µA', 'Conversions de mV en µV'):
        return ('Impédance en régime sinusoïdal', 'Un dipôle reçoit 600 mV efficaces et laisse passer 20 mA efficaces. Calcule le module de son impédance.',
                'U = 0,600 V et I = 0,020 A. Le rapport des valeurs efficaces donne |Z| = U/I = 30 Ω. Il ne donne pas le déphasage.')
    if family in ('Volume', 'Conversions de g en mg', 'Conversions de kg en g', 'Conversions de mL en µL'):
        ml = n or {'Conversions de g en mg':100, 'Conversions de kg en g':250, 'Conversions de mL en µL':500}.get(family)
        if ml:
            return ('Concentration massique', f'Une solution de volume final {ml} mL contient {3*ml} mg de soluté. Détermine la concentration massique en g/L.',
                    f'On divise la masse du soluté par le volume final de solution. Cm = {3*ml}/{ml} = 3 mg/mL = 3 g/L. La masse volumique utiliserait la masse totale de la solution.')
    if not n:
        return
    if family == 'Vitesse' and not n % 3:
        v = n // 3
        return ('Équation horaire', f'Un mobile avance uniformément de {n} m en 3 s dans le sens positif. À t = 0, son abscisse est −2 m. Établis x(t) et calcule x(5 s).',
                f'v = {n}/3 = {v} m/s. La loi horaire est x(t) = −2 + {v}t en unités SI. Après 5 s, x = {5*v-2} m.')
    if family == 'Pesanteur':
        return ('Mouvement dans un champ uniforme', f'Un colis de {n} kg tombe sans vitesse initiale ni frottement depuis 45 m. Pour g = 10 m/s², quand atteint-il le sol ?',
                f'Le poids vaut {10*n} N. En divisant par la masse, on obtient une accélération de 10 m/s² vers le bas. Avec un axe ascendant, y(t) = 45 − 5t². La racine positive de y(t) = 0 est 3 s.')
    if family == 'Circuit':
        return ('Impédance du circuit RLC série', f'Deux résistances de {n} Ω sont en série avec une bobine idéale et un condensateur. À la fréquence étudiée, XL − XC = {2*n} Ω. Détermine le module de l’impédance.',
                f'R = {2*n} Ω. En régime sinusoïdal, |Z| = √(R² + (XL − XC)²) = {2*n}√2 Ω. La réactance intervient en quadrature avec la résistance.')
    if family == 'Énergie électrique':
        return ('Puissance moyenne en alternatif', f'Un récepteur alimenté en régime sinusoïdal absorbe {n} W sous {2*n} V efficaces avec un courant efficace de 1 A. Détermine son facteur de puissance.',
                f'P = UI cos φ. Donc cos φ = {n}/({2*n} × 1) = 0,5. La puissance apparente vaut {2*n} VA et la puissance active en représente la moitié.')
    if family == 'Lumière':
        return ('Équivalence masse-énergie', f'Un système perd une masse de {n} × 10⁻¹⁶ kg en libérant de l’énergie. Quelle énergie est libérée pour c ≈ 3 × 10⁸ m/s ?',
                f'E = Δm c². Le carré de la célérité vaut environ 9 × 10¹⁶ m²/s². Les puissances de dix se compensent, donc E ≈ {9*n} J.')


def evidence(row):
    task = problem(row)
    if task:
        card = row['content']['blocks'][1]
        if card['type'] == 'card' and card['data'] == dict(text=task[1], answer=task[2]):
            return task[0]


def fix(row):
    task = problem(row)
    if not task or evidence(row):
        return row
    updated = deepcopy(row)
    doc = updated['content']
    card = doc['blocks'][1]['data']
    if card['text'] != 'Comment appliquer cette notion ?':
        doc['blocks'][4]['data']['text'] += ' ' + card['text'] + ' ' + card['answer']
    card.update(text=task[1], answer=task[2])
    doc['skill'] = task[0] + ' · ' + doc['skill'][:160]
    updated['version'] += 1
    return updated
