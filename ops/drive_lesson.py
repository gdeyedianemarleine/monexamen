"""Build one local Flutter workshop from a Drive excerpt, without a remote model.

These heuristic checks cannot establish that a document is anonymous.
When no numeric model applies, test precise recall of the actual passage; never
infer a solution to an exam question or present an OCR fragment as a correction.
"""
import json
import re
import unicodedata
from pathlib import Path

from .drive_class import _SUBJECTS as DRIVE_SUBJECTS
from .workshops import TRACKS, block, digest as fingerprint

_catalog = json.loads((Path(__file__).resolve().parents[1] / 'web/catalog.json').read_bytes())
SUBJECTS = frozenset(_catalog['subjects'] + _catalog['technicalSubjects']) | set(DRIVE_SUBJECTS) | {
    'Connaissance du monde contemporain', 'Étude de cas',
    'Économie générale, économie d’entreprise et droit',
}
_PRIVATE = re.compile(
    r'@|https?\s*:|www\.|\b(?:whatsapp|matricule|telephone|courriel|e-?mail|'
    r'prenoms?|nom et prenoms?|date de naissance|adresse postale|identifiant|'
    r'numero de table|carte nationale|mot de passe|cni)\b|'
    r'\b(?:nom|contact|tel|adresse|eleve|candidat|professeur|auteur|signature)\s*[:.=]|'
    r'\b(?:mme|mlle|monsieur|madame)\s+\w+|\b(?:nom|eleve|candidat)\s+(?:et\s+)?prenom|'
    r'\b(?:je m.appelle|ne[e]? le|residant a|domicilie[e]? a)\b|'
    r'(?<!\d)(?:\+?225[ .-]?)?(?:0[157]|2[157])(?:[ .-]?\d{2}){4}(?!\d)|'
    r'\+\d{1,3}(?:[ ().-]*\d){7,}|\b\d{7,}[a-z]?\b|'
    r'\b\w+\.(?:pdf|docx?|xlsx?|png|jpe?g|txt)\b'
)
_WORD = re.compile(r'\b[^\W\d_]{3,32}\b')
_STOP = frozenset("""
avec être sont sera cette notre votre chaque comme pour dans entre vers très alors tout tous
toutes ainsi mais existe peut sous selon leur leurs sans quand dont plus moins permet encore
permettent deux trois quatre aussi donne donné donnée suivante suivant lequel laquelle quelle
quelles exercice activité chapitre leçon réponse page sujet question corrigé cours texte document
définition exemple application partie situation problème trouve calculer calcule détermine montre
explique justifie déduire figure tableau mesure représente appelée appelle dire partir seulement
the and the that this with from these which when where what have into there their through
para como esta entre cuando donde unos unas avec oder eine einer eines durch sind wird auch
""".split())
_ANCHOR = frozenset("""
le la les une un au des du dans sur pour par de aux à avec qui que si il on ce en où est sont se
soit donc égale vaut correspond appelle désigne signifie devient permet représente mesure
is are an a the of for on in to and es en los las un una de del que por para con se son
ist der die das den ein eine einer zu mit für und sind wird im von
""".split())


def _plain(text):
    return ''.join(c for c in unicodedata.normalize('NFKD', text.casefold())
                   if not unicodedata.combining(c))


def _passages(text):
    """Ignore file headings, short OCR noise, personal signatures and broken lines."""
    if not isinstance(text, str) or not 24 <= len(text) <= 5_000_000:
        raise ValueError('Extrait absent, trop court ou trop long.')
    text = unicodedata.normalize('NFKC', text)
    if (_PRIVATE.search(_plain(text)) or re.search(r'[\x00-\x08\u200b-\u200f\u202a-\u202e\ufffd]', text)
            or re.search(r'\b(?:M\.|Élève|Candidat|Professeur|Signé par)\s+[A-ZÀ-ÖØ-Þ]\w{2,}', text)):
        raise ValueError('Données privées, lien ou texte non exploitable.')
    headings = {_plain(name) for name in SUBJECTS} | {'sciences physiques'}
    for name in re.findall(r'(?m)^[ \t]*([A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]{2,} +[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]{2,})[ \t]*$', text):
        if _plain(name) not in headings:
            raise ValueError('Signature potentielle à contrôler.')
    sentences = []
    for piece in re.split(r'(?<=[.!?])\s+|[\n\r\f]+', text):
        line = ' '.join(piece.split())
        if not 24 <= len(line) <= 380 or re.search(r'[<>_{}|]|(.)\1{4}', line):
            continue
        words = re.findall(r"\b[^\W\d_]+\b", line.lower())
        if (len(set(words)) < 5 or not _ANCHOR.intersection(words)
                or sum(map(len, words)) < len(line)*.55
                or any(len(w) > 35 for w in words)
                or sum(bool(re.search(r'[aeiouy]', _plain(w))) for w in words) < len(words)*.65):
            continue
        # Avoid anonymous name lists, OCR stamps and unmarked answer sheets.
        if re.search(r'\b[A-ZÀ-ÖØ-Þ][^\W\d_]{2,} +[A-ZÀ-ÖØ-Þ][^\W\d_]{2,}\b', line):
            continue
        if re.search(r'\b(?:nom|prenom|signature|matricule|candidat|contact|whatsapp)\b', _plain(line)) and re.search(r'[a-zà-ÿ] +[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]{2,}',line):
            raise ValueError('Données personnelles possibles.')
        sentences.append(line)
        if len(sentences) == 80:
            break
    if not sentences:
        raise ValueError('Aucune phrase pédagogique exploitable.')
    return sentences


def _numerical(lines, subject):
    for line in lines:
        if subject == 'Physique-Chimie' and re.search(r'\bmasse et (?:le )?poids\b', line, re.I):
            return (
                'Masse et poids · du kilogramme au newton',
                'La masse se mesure en kilogrammes avec une balance. Le poids est une force mesurée en newtons avec un dynamomètre. On utilise P = m × g.',
                'Si on transporte un sac de la Terre à la Lune, quelle grandeur reste identique ?',
                'Sa masse ne change pas. Son poids diminue car la pesanteur lunaire est plus faible.',
                'Sur Terre, on prend g = 10 N/kg. Quel est le poids d’une bouteille de 750 g ?',
                ['7,5 N', '75 N', '7 500 N'],
                'Convertis 750 g en 0,75 kg. Le poids vaut 0,75 × 10 = 7,5 N.',
                'Un cartable pèse 30 N dans un lieu où g = 10 N/kg. Sa masse est de ____ kg.',
                '3', 'La masse vaut P ÷ g, soit 30 ÷ 10 = 3 kg.',
                'Avant de calculer le poids, convertis la masse en kilogrammes. Exprime le résultat en newtons.')
        if subject == 'Physique-Chimie' and re.search(r'\bloupe\b.*\blentilles?\b', line, re.I):
            return (
                'Loupe et lentilles · faire la mise au point',
                'Une loupe utilise une lentille convergente. Si le texte est entre la lentille et son foyer, son image est droite, virtuelle et agrandie.',
                'Comment reconnaître une lentille convergente en verre dans l’air au toucher ?',
                'Elle est plus épaisse au centre que sur les bords.',
                'Une loupe a une distance focale de 8 cm. Où placer un timbre pour en voir une image droite et agrandie ?',
                ['À 4 cm de la lentille', 'À 8 cm de la lentille', 'À 16 cm de la lentille'],
                '4 cm est inférieur à la distance focale de 8 cm. Le timbre se trouve entre le foyer et la lentille.',
                'Pour lire de petits caractères à la loupe, on utilise une lentille ____.',
                'convergente', 'La lentille convergente permet de grossir les caractères.',
                'Pour observer à la loupe, rapproche la lentille du texte puis ajuste la distance. Ne regarde jamais le Soleil à travers une loupe.')
        inductance = re.search(r'\bL\s*=\s*([1-9]\d{0,2})\s*mH\b', line)
        if subject == 'Physique-Chimie' and inductance and 'bobine' in line.lower():
            m = int(inductance[1])
            return (
                'Auto-induction · énergie d’une bobine',
                f'Une bobine d’inductance {m} mH emmagasine de l’énergie lorsque le courant la traverse. En joules, E = L × I² / 2 avec L en henrys et I en ampères.',
                'Quel effet a le doublement de l’intensité sur cette énergie à inductance constante ?',
                'Elle est multipliée par quatre, car le courant intervient au carré.',
                f'Pour une inductance de {m} mH et un courant de 2 A, quelle énergie est stockée ?',
                [f'{2*m} mJ', f'{m} mJ', f'{4*m} mJ'],
                f'E = {m} × 2² / 2 = {2*m} mJ. Le préfixe milli correspond à un millième.',
                f'La même bobine de {m} mH est parcourue par un courant de 4 A. E = ____ mJ.',
                str(8*m), f'E = {m} × 4² / 2 = {8*m} mJ.',
                'À courant constant, doubler l’inductance double l’énergie. À inductance constante, doubler le courant quadruple l’énergie.')
        if subject in {'Physique-Chimie', 'Physique appliquée', 'Électrotechnique', 'Électronique'}:
            match = re.search(r'(?<![\w.,+−-])([1-9]\d{0,2})\s*(?:Ω|ohms?)\b', line, re.I)
            if match and re.search(r'\b(?:résistance|conducteur|résistor|ohmique)\b', line, re.I):
                r = int(match[1])
                return (
                    f'Loi d’Ohm · résistance de {r} Ω',
                    f'Pour un conducteur ohmique, la tension U en volts vaut R × I. Reprenons une résistance de {r} Ω et faisons varier le courant.',
                    f'Quelle tension obtient-on avec {r} Ω et 1 A ?',
                    f'{r} V, car U = {r} × 1.',
                    f'Un courant de 3 A traverse cette résistance de {r} Ω. Quelle est la tension ?',
                    [f'{3*r} V', f'{r} V', f'{2*r} V'],
                    f'U = R × I = {r} × 3 = {3*r} V.',
                    f'Pour R = {r} Ω et U = {4*r} V, I = ____ A. Écris le nombre.',
                    '4', f'I = U ÷ R = {4*r} ÷ {r} = 4 A.',
                    'À résistance constante, doubler le courant double la tension.')
        if subject == 'Mathématiques' and re.search(r'\b(?:triangle rectangle|hypoténuse|pythagore)\b', line, re.I):
            return (
                'Triangle rectangle · retrouver un côté',
                'Le carré de l’hypoténuse est la somme des carrés des deux autres côtés. Trace un triangle ABC rectangle en A.',
                'Dans ABC rectangle en A, quel côté est l’hypoténuse ?',
                'BC, le côté opposé à l’angle droit.',
                'Si AB = 6 cm et AC = 8 cm, que vaut BC ?',
                ['10 cm', '14 cm', '100 cm'],
                'BC² = 6² + 8² = 100 cm². La longueur BC vaut donc 10 cm.',
                'Dans un autre triangle rectangle, un côté de l’angle droit mesure 5 cm et l’hypoténuse 13 cm. L’autre côté mesure ____ cm.',
                '12', '13² − 5² = 144 et la racine carrée de 144 vaut 12.',
                'Pour trouver un côté de l’angle droit, retranche les carrés avant de prendre la racine carrée.')


def _recall(lines):
    entries = []
    terms = {}
    skip = _STOP | _ANCHOR
    for sentence in lines:
        if not sentence.endswith(('.', '!', '?')) or sentence.endswith(('...', '…')):
            continue
        words = [w for w in _WORD.findall(sentence) if len(w) >= 3
                 and w.lower() not in skip
                 and sentence.lower().count(w.lower()) == 1]
        if words:
            entries.append((sentence, words))
            for word in words:
                terms.setdefault(word.lower(), word)
    if len(terms) < 2:
        raise ValueError('Pas assez de notions distinctes pour construire un quiz.')
    # Prefer an explicit relationship, then a second example using a different term.
    entries.sort(key=lambda item: not re.search(
        r'\b(?:est|sont|signifie|désigne|permet|mesure|is|are|es|ist)\b',item[0],re.I))
    first, words = entries[0]
    answer = words[0]
    second, gap = next(((line, w) for line, choices in entries[1:]+entries[:1]
                         for w in choices if w.lower() != answer.lower()))
    distractors = sorted((w for w in terms if w != answer.lower()),
                          key=lambda w: abs(len(w)-len(answer)))[:2]

    def blank(line, word):
        return re.sub(r'\b'+re.escape(word)+r'\b','____',line,count=1)

    if len(distractors)==1:
        # Only when no third term occurs, use a clearly absent alternative.
        distractors.append('Aucun de ces mots')
    excerpt = first if first == second else first+'\n\n'+second
    return (
        f'{answer.capitalize()} et {gap.lower()}',
        'Lis cet extrait et observe le rôle de chaque terme.\n\n'+excerpt,
        f'Quelle phrase de l’extrait contient « {answer.lower()} » ?',first,
        'Retrouve le terme exact du passage.\n'+blank(first,answer),
        [answer.lower(),*distractors],f'Le passage utilise « {answer.lower()} ». {first}',
        'Complète de mémoire avec le mot du passage.\n'+blank(second,gap),
        gap.lower(),second,
        f'Reformule avec tes mots le passage en utilisant « {answer.lower()} » et « {gap.lower()} ».\n{excerpt}')


def generate(text: str, level: str, series: list[str], subject: str, digest: str) -> dict:
    """Return one parseWorkshops row. The caller supplies the original file SHA-256."""
    if (not isinstance(subject,str) or subject not in SUBJECTS
            or not isinstance(series,list)
            or not all(isinstance(s,str) and s in TRACKS for s in series)
            or len(set(series)) != len(series)
            or not (level == 'BEPC' and not series or level == 'BAC' and series)
            or not isinstance(digest,str) or not re.fullmatch('[0-9a-fA-F]{64}',digest)):
        raise ValueError('Niveau, série, matière ou empreinte invalide.')
    lines = _passages(text)
    title, intro, card, back, prompt, options, reason, gap, answer, why, summary = (
        _numerical(lines,subject) or _recall(lines))
    tracks = sorted(series)
    key = fingerprint(json.dumps([digest.lower(),level,tracks,subject]))[:32]
    position = int(key[:8],16)%3
    options.insert(position, options.pop(0))
    blocks = [block('text',intro),block('card',card,answer=back),
              block('choice',prompt,options=options,answer=position,feedback=reason),
              block('gap',gap,answer=answer,feedback=why),block('summary',summary)]
    content = dict(title=title,subject=subject,skill=f'Maîtriser la notion « {title} ».',
                   level=level,schema=1,blocks=blocks,source='Atelier MISSION')
    return dict(id=key,series=tracks,version=int(fingerprint(json.dumps(content))[:7],16),
                content=content)
