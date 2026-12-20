"""Create two to five distinct, level-scoped revision workshops per source.

The registered corpus contains signatures, exercise headers and noisy OCR. It
only selects authored concepts; no OCR text or source name is exported from it.
"""
import json
from pathlib import Path
import re

from .fix_bepc import for_source
from .drive_lesson import SUBJECTS, generate, _numerical, _passages, _recall
from .workshops import TRACKS, block, digest as hash_text, plain

_ROOT = Path(__file__).resolve().parents[1]
_KNOWN = {r['sha256']: (r['level'], sorted(r['series']), r['subject'])
          for r in json.loads((_ROOT / 'offline/drive_sources.json').read_bytes())}
_RULES = []
for name in ('workshops', 'workshop_other'):
    for line in (_ROOT / 'content' / (name + '.txt')).read_text().splitlines():
        if line and not line.startswith('#'):
            lv, sub, words, *fields = line.split('|')
            _RULES.append((lv, sub, re.compile(r'\b(?:' + words.replace(';', '|') + ')'), fields))


def _application(text, subject, n):
    """Each calculation states its own assumptions and uses new, synthetic values."""
    def has(pattern):
        return re.search(r'\b(?:' + pattern + ')', text)

    if subject in {'Physique-Chimie', 'Physique appliquée', 'Électronique',
                   'Électrotechnique', 'Technologie et physique appliquée'}:
        if has('loupe|lentille|vergence|myopie'):
            yield (f'Optique · lentille de {n} dioptries', 'Dans l’air, la vergence d’une lentille mince est l’inverse de sa distance focale exprimée en mètres.',
                   'Quel est le signe de la vergence d’une lentille convergente ?', 'Sa vergence est positive.',
                   f'Une lentille a une vergence de +{n} dioptries. Par combien diviser 1 pour obtenir sa distance focale en mètres ?',n,'',f'On calcule 1 ÷ {n}.',
                   'Pour une distance focale de 25 cm, la vergence est de ____ dioptries.',4,'25 cm correspondent à 0,25 m. On calcule 1 ÷ 0,25 = 4.')
        if has('ohm|circuit|resistance|voltm|intensite du courant|tension electrique'):
            yield (f'Circuit · deux résistances de {n} Ω', 'En série, les résistances s’additionnent.',
                   'Quelle grandeur reste identique dans chaque dipôle en série ?', 'L’intensité du courant.',
                   f'Deux résistances de {n} Ω sont en série. Quelle est la résistance équivalente ?',
                   2*n, 'Ω', f'{n} + {n} = {2*n} Ω.',
                   f'Avec trois de ces résistances en série, on obtient ____ Ω.',3*n,f'3 × {n} = {3*n}.')
            yield (f'Énergie électrique · lampe de {n} W', 'À puissance constante, E = P × t. Avec les watts et les secondes, on obtient des joules.',
                   'Que devient l’énergie consommée quand la durée double à puissance constante ?', 'Elle double.',
                   f'Une lampe de {n} W fonctionne 5 s. Quelle énergie consomme-t-elle ?',5*n,'J',f'{n} × 5 = {5*n} J.',
                   f'Pour consommer {7*n} J, la même lampe doit fonctionner ____ s.',7,f'{7*n} ÷ {n} = 7.')
        if has('poids|dynamometre|pesanteur|masse et'):
            yield (f'Pesanteur · un colis de {n} kg', 'Le poids est une force. Pour une masse en kg, multiplie par g en N/kg.',
                   'Un dynamomètre indique-t-il une masse ou une force ?', 'Il indique une force en newtons.',
                   f'Quel est le poids de {n} kg pour g = 10 N/kg ?',10*n,'N',f'{n} × 10 = {10*n} N.',
                   f'Au même endroit, un poids de {20*n} N correspond à ____ kg.',2*n,f'{20*n} ÷ 10 = {2*n}.')
        if has('masse volumique|volume|densite'):
            yield (f'Volume · un échantillon de {n} cm³', 'Pour une substance homogène, la masse volumique est le quotient m/V.',
                   'Deux blocs du même matériau homogène ont-ils la même masse volumique à température et pression identiques ?', 'Oui, même si leurs volumes diffèrent.',
                   f'Un solide de {n} cm³ a une masse de {4*n} g. Quelle est sa masse volumique ?',4,'g/cm³',f'{4*n} ÷ {n} = 4.',
                   f'Un bloc de {2*n} cm³ du même matériau a une masse de ____ g.',8*n,f'4 × {2*n} = {8*n}.')
        if has('cinematique|rectiligne|vitesse|trajectoire|mouvement|equation horaire'):
            yield (f'Vitesse · trajet de {3*n} m', 'À vitesse constante, la distance est égale au produit de la vitesse par le temps.',
                   'Comment obtenir la durée du trajet à vitesse constante non nulle ?', 'Divise la distance par la vitesse.',
                   f'Un mobile parcourt {3*n} m en 3 s. Quelle est sa vitesse moyenne ?',n,'m/s',f'{3*n} ÷ 3 = {n}.',
                   'À cette vitesse, il parcourt ____ m en 8 s.',8*n,f'{n} × 8 = {8*n}.')
        if has('acide|basique|ph |dosage'):
            acidity = 1+n%5
            yield (f'Dilution · pH initial de {acidity}', 'À 25 °C, diluer une solution acide avec de l’eau pure rapproche son pH de 7.',
                   'De quel côté de 7 se situe le pH d’une solution acide à 25 °C ?', 'Il est inférieur à 7.',
                   f'Le pH passe de {acidity} à {acidity+1}. De combien a-t-il augmenté ?',1,'unité',f'{acidity+1} − {acidity} = 1.',
                   'À 25 °C, une solution aqueuse neutre a un pH de ____.',7,'À cette température, le pH de neutralité vaut 7.')
        if has('integrateur|derivateur|amplificateur operationnel'):
            yield (f'Intégrateur · rampe de {n} V/s','Si un intégrateur idéal produit une pente constante, la variation de tension vaut pente × durée, hors saturation.',
                   'À quoi ressemble une sortie dont la pente est constante ?', 'Sa courbe est une droite.',
                   f'La pente est {n} V/s. Quelle variation obtient-on en 2 s ?',2*n,'V',f'{n} × 2 = {2*n}.',
                   f'À cette pente, une variation de {3*n} V prend ____ s.',3,f'{3*n} ÷ {n} = 3.')
        if has('lumiere|photon|onde lumineuse'):
            yield (f'Lumière · trajet de {n} microsecondes','Dans le vide, la lumière parcourt environ 300 m par microseconde.',
                   'Quelle durée faut-il retenir pour un écho lumineux ?', 'La mesure inclut l’aller et le retour.',
                   f'Quelle distance la lumière parcourt-elle dans le vide en {n} µs environ ?',300*n,'m',f'300 × {n} = {300*n}.',
                   f'Si ces {n} µs correspondent à un aller-retour, le miroir est à environ ____ m.',150*n,f'{300*n} ÷ 2 = {150*n}.')
        if has('nucleaire|radioacti|desintegration|fission|fusion nucle'):
            yield (f'Noyaux · un échantillon de {4*n} mg','Après une demi-vie, la quantité moyenne de radionucléide initial est divisée par deux.',
                   'Au bout de deux demi-vies, quelle fraction du radionucléide initial reste en moyenne ?', 'Un quart.',
                   f'Quelle masse moyenne reste-t-il sur {4*n} mg après une demi-vie ?',2*n,'mg',f'{4*n} ÷ 2 = {2*n}.',
                   'Après la deuxième demi-vie, il reste en moyenne ____ mg de ce radionucléide.',n,f'{2*n} ÷ 2 = {n}.')
        if has('induction|bobine|inductance|rlc|magnetique'):
            yield (f'Bobine · inductance de {n} mH', 'L’énergie magnétique d’une bobine idéale vaut LI²/2. Si L est en mH et I en A, le résultat est en mJ.',
                   'Quand le courant double à inductance constante, par combien l’énergie est-elle multipliée ?', 'Par quatre.',
                   f'Une bobine de {n} mH est traversée par 2 A. Quelle énergie stocke-t-elle ?',2*n,'mJ',f'{n} × 2² ÷ 2 = {2*n}.',
                   'Pour une intensité de 4 A, l’énergie devient ____ mJ.',8*n,f'{n} × 4² ÷ 2 = {8*n}.')
    elif subject == 'Sciences de la Vie et de la Terre' and has('photosynthese|chlorophylle'):
        yield ('Photosynthèse · le devenir du carbone','Le bilan simplifié de la formation de glucose par photosynthèse est 6 CO₂ + 6 H₂O → C₆H₁₂O₆ + 6 O₂, en présence de lumière.',
               'Quelle molécule de l’air fournit le carbone du glucose ?', 'Le dioxyde de carbone.',
               'Combien d’atomes de carbone contient une molécule de glucose ?',6,'','Dans C₆H₁₂O₆, l’indice 6 suit le symbole C.',
               'Pour produire deux molécules de glucose, le bilan consomme ____ molécules de CO₂.',12,'Deux fois six molécules donnent douze molécules.')
        yield ('Photosynthèse · comparer les feuilles','Pour étudier le rôle de la lumière, on compare des feuilles similaires éclairées ou placées dans le noir, toutes les autres conditions restant identiques.',
               'Pourquoi faut-il conserver la même température ?', 'Pour isoler l’effet de la lumière.',
               'Dans cette expérience, combien de facteurs fait-on varier volontairement ?',1,'','L’éclairement seul est modifié.',
               'On mesure 14 bulles de gaz par minute à la lumière et 2 dans le noir. L’écart est de ____ bulles par minute.',12,'14 − 2 = 12. Le comptage est un indice, il ne détermine pas la nature du gaz.')
    elif subject == 'Mathématiques':
        if has('calcul litteral|developpe|factoris|distributivite|equation'):
            yield (f'Distributivité · facteur {n}','Distribue le facteur devant les parenthèses sur chacun des termes de la somme.',
                   f'Comment développer {n}(x + 2) ?', f'{n}x + {2*n}.',
                   f'Dans {n}(x + 3), quel est le terme constant après développement ?',3*n,'',f'{n} × 3 = {3*n}.',
                   f'Complète {n}x + {5*n} = {n}(x + ____).',5,f'{5*n} ÷ {n} = 5.')
        if has('pythagore|triangle rectangle|hypotenuse'):
            yield (f'Pythagore · un rectangle de largeur {3*n} cm', 'Une diagonale partage un rectangle en deux triangles rectangles.',
                   'Quel segment forme l’hypoténuse dans chacun de ces triangles ?', 'La diagonale du rectangle.',
                   f'Le rectangle mesure {3*n} cm sur {4*n} cm. Combien mesure sa diagonale ?',5*n,'cm',f'{3*n}² + {4*n}² = {(5*n)**2} = {5*n}².',
                   'Si les deux dimensions doublent, la diagonale vaut ____ cm.',10*n,'Toutes les longueurs sont multipliées par deux.')
        if has('limite|asymptote|fonction rationnelle|continuite'):
            yield (f'Limite · la fonction {n} + 1/x', 'Quand x tend vers +∞, le terme 1/x tend vers zéro.',
                   f'Quelle est l’asymptote horizontale de y = {n} + 1/x ?',f'La droite y = {n}.',
                   f'Pour x = 1, combien vaut {n} + 1/x ?',n+1,'',f'{n} + 1 = {n+1}.',
                   f'Lorsque x tend vers +∞, {n} + 1/x tend vers ____.',n,f'La limite est {n} + 0.')
        if has('probabilite|evenement contraire|tirage|urne'):
            yield (f'Dénombrement · {n} boules rouges','Lors d’un tirage équiprobable, la probabilité est le rapport du nombre de cas favorables au nombre de cas possibles.',
                   'Pourquoi faut-il changer le dénominateur après un tirage sans remise ?', 'Il reste une boule de moins.',
                   f'Une urne contient {n} rouges et {2*n} bleues. Combien de boules contient-elle ?',3*n,'',f'{n} + {2*n} = {3*n}.',
                   'Après avoir enlevé une rouge, il reste ____ boules rouges.',n-1,f'{n} − 1 = {n-1}.')


def _row(metadata, values):
    level, series, subject, digest = metadata
    title, intro, question, back, quiz, options, reason, gap, answer, feedback, summary = values
    key = hash_text(json.dumps([digest, level, series, subject, title]))[:32]
    pos = int(key[:8], 16) % 3
    options = list(options)
    options.insert(pos, options.pop(0))
    blocks = [block('text', intro), block('card', question, answer=back),
              block('choice', quiz, options=options, answer=pos, feedback=reason),
              block('gap', gap, answer=answer, feedback=feedback), block('summary', summary)]
    doc = dict(title=title, subject=subject, skill=quiz[:200], level=level,
               schema=1, blocks=blocks, source='Atelier MISSION')
    return dict(id=key, series=series, version=int(hash_text(json.dumps(doc))[:7],16),content=doc)


def _sequence(lines, metadata, title):
    """Ask the learner to restore the original order, never grade alternative grammar."""
    for line in lines:
        tokens = line.split()
        if not 5 <= len(tokens) <= 34:
            continue
        cut = len(tokens) // 3
        first, second, third = (' '.join(part) for part in
                               (tokens[:cut], tokens[cut:2*cut], tokens[2*cut:]))
        if len({first.lower(), second.lower(), third.lower()}) != 3:
            continue
        # Quoting small fragments avoids learner confusion with arbitrary new sentences.
        options = [second, first, third]
        missing = [w for w in re.findall(r'\b[^\W\d_]{3,30}\b', third)
                   if line.lower().count(w.lower()) == 1]
        if not missing:
            continue
        answer = max(missing, key=len)
        prompt = line.replace(answer, '____', 1)
        return _row(metadata, (
            'Remettre en ordre · '+title,
            'Repère le début, le développement et la fin de cette phrase.\n'+line,
            f'Quel fragment précède « {third} » dans la phrase étudiée ?',
            f'« {second} » précède directement « {third} ».',
            f'Complète selon l’ordre exact du passage.\n« {first} » → ____ → « {third} »',
            options, f'La phrase d’origine est « {line} ».',
            'Retrouve le mot manquant dans le dernier fragment.\n'+prompt,
            answer, f'La phrase se termine par « {third} ».',
            f'Redis la phrase de mémoire à partir de « {first} », puis vérifie.\n{line}'))
    return None


def generate_many(text: str, level: str, series: list[str], subject: str, digest: str) -> list[dict]:
    if (not isinstance(text,str) or not 24 <= len(text) <= 5_000_000
            or not isinstance(digest,str) or not re.fullmatch('[0-9a-f]{64}', digest)
            or not isinstance(series,list) or not all(isinstance(s,str) and s in TRACKS for s in series)
            or len(series)!=len(set(series)) or not isinstance(subject,str) or subject not in SUBJECTS
            or not (level=='BEPC' and not series or level=='BAC' and series)):
        raise ValueError('Extrait ou parcours invalide.')
    series = sorted(series)
    metadata = (level, series, subject, digest)
    rows = []
    if digest in _KNOWN:
        if _KNOWN[digest] != metadata[:3]:
            raise ValueError('Classe différente du registre.')
        # Numeric models interpolate only bounded numbers, never source strings.
        # Scan the initial statements just as the single-lesson generator does.
        try:
            lines = _passages(text[:7000])
            if _numerical(lines, subject):
                rows.append(generate(text[:7000], level, series, subject, digest))
        except ValueError:
            pass
    else:
        # New sources must satisfy the normal contact and readability checks.
        if subject == 'Allemand':
            # The article and following noun both start with a capital in German.
            # Lowercase the article for the name heuristic only.
            screened = re.sub(r'(?m)^(Die|Das|Der|Ein|Eine) ', lambda m:m[0].lower(), text)
            lines = _passages(screened)
            lines = [s[:1].upper()+s[1:] if s[:1].upper()+s[1:] in text else s for s in lines]
        else:
            lines = _passages(text)
        if _numerical(lines,subject):
            rows.append(generate(text, level, series, subject, digest))
    words = plain(text)
    n = 3 + int(hash_text(digest)[:8],16) % 95
    applications = []
    for title, intro, question, back, quiz, value, unit, reason, gap, answer, why in _application(words,subject,n):
        options = [f'{x} {unit}'.strip() for x in (value,value+1,value*2+1)]
        applications.append(_row(metadata,(title,intro,question,back,quiz,options,reason,gap,str(answer),why,intro)))
    if level == 'BEPC':
        # The term “magnétique” also occurs in oxidation and ordinary force
        # problems. Likewise, “limite” need not refer to calculus. Never
        # assign an advanced template on the strength of such words alone.
        applications = [for_source(row, digest) for row in applications]
        excluded = {'Bobine', 'Auto-induction', 'Intégrateur', 'Noyaux', 'Limite'}
        def supported(row):
            return row['content']['title'].partition(' · ')[0] not in excluded

        rows = [row for row in rows if supported(row)]
        applications = [row for row in applications if supported(row)]
    matches = []
    for lv,sub,pattern,fields in _RULES:
        if (lv,sub)==(level,subject):
            match = pattern.search(words)
            if match:
                matches.append((match.start(),fields))
    # Prioritise the first learning objectives over incidental words in long textbooks.
    models = []
    for _,fields in sorted(matches):
        title, concept, example, prompt, correct, b, c, feedback, gap, answer, reason = fields
        models.append(_row(metadata,(title,concept,'Comment appliquer cette notion ? '+title,example,
                                   prompt,[correct,b,c],feedback,gap,answer,reason,concept)))
    rows.extend(models[:1] + applications[:3] + models[1:] + applications[3:])
    if len(rows) < 2 and digest not in _KNOWN:
        # This branch is restricted to new, screened, readable passages. Never
        # reproduce the unedited multi-page OCR of a historical document.
        eligible = lines
        if level == 'BEPC' and subject in ('Mathématiques', 'Physique-Chimie'):
            # Do not reintroduce an advanced lesson through the quotation fallback.
            advanced = r'\b(?:inductance|auto induction|bobine|integrateur|radioactiv|asymptote|limite|continuite)'
            eligible = [s for s in lines if not re.search(advanced, plain(s))]
        clean = [s for s in eligible if not re.search(
            r'\b(?:élève|professeur|candidat|registre|contact|domicile|inscription|nom|prénom|student|address|phone)\b'
            r'|\d{5,}|[\[\]\\]', s, re.I)]
        if not clean:
            raise ValueError('Aucun extrait utilisable.')
        recall = _recall(clean)
        if not rows or rows[0]['content']['title'] != recall[0]:
            if not rows and clean == lines and subject != 'Allemand':
                rows.append(generate(text,level,series,subject,digest))
            else:
                rows.append(_row(metadata,recall))
        sequence = _sequence(clean,metadata,recall[0])
        if sequence:
            rows.append(sequence)
    if len(rows) < 2:
        raise ValueError('Deux notions ou applications fiables sont nécessaires.')
    return rows[:5]
