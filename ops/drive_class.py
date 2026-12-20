"""Suggest private Drive classifications. Uncertain sources require studio review."""
import re
import unicodedata

if __package__:
    from .drive_sources import SERIES
else:
    from drive_sources import SERIES

# Ordered by specificity. Consume compound names before shorter synonyms.
_SUBJECTS = {
    'EPS': r'eps|education physique et sportive',
    'Éducation musicale': r'education musicale|musique',
    'EDHC': r'edhc|education aux droits de l homme et a la citoyennete',
    'Arts plastiques': r'arts? plastiques?',
    'Sciences de la Vie et de la Terre': r'svt|s v t|sciences? de la vie et de la terre',
    'Histoire-Géographie': r'histoire(?: et)? geo(?:graphie)?|histoire|geographie|hg',
    'Mathématiques': r'maths?|mathematiques?',
    'Français': r'francais|orthographe|dictee',
    'Anglais': r'anglais|english',
    'Allemand': r'allemand|deutsch',
    'Espagnol': r'espagnol|espanol',
    'Philosophie': r'philo(?:sophie)?',
    'Informatique': r'informatique|tice',
    'Technologie et physique appliquée': r'technologie et physique appliquee',
    'Physique appliquée': r'physique appliquee',
    'Physique-Chimie': r'pc|p c|sciences? physiques?(?: et chimiques?)?|physique(?: et)? chimie|physique|chimie',
    'Technologie': r'technologie',
    'Électronique': r'electronique',
    'Électrotechnique': r'electrotechnique',
    'Mécanique': r'mecanique',
    'Génie civil': r'genie civil',
    'Dessin technique': r'dessin (?:technique|industriel)',
    'Construction mécanique': r'construction mecanique',
    'Sciences économiques et sociales': r'sciences economiques et sociales|ses',
    'Économie et gestion': r'economie et gestion',
    'Économie': r'economie(?: generale)?|sciences economiques',
    'Comptabilité': r'compta(?:bilite)?',
    'Gestion administrative': r'gestion administrative',
    'Gestion': r'gestion',
    'Droit': r'droit',
    'Secrétariat': r'secretariat',
}
# A single regex consumes the longest matching label at each position.
_LABELS = list(_SUBJECTS)
_MATCH = re.compile(r'\b(?:' + '|'.join(f'({x})' for x in _SUBJECTS.values()) + r')\b')
_GROUPS = {'cd': ['C', 'D'], 'cde': ['C', 'D', 'E'], 'a1a2': ['A1', 'A2']}
_CODES = '|'.join(sorted([s.lower() for s in SERIES] + list(_GROUPS), key=len, reverse=True))
_BAC = r'(?:bac(?:calaureat)?|terminales?|tles?|tales?)'
_CLASS = re.compile(rf'\b(?:{_BAC} *(?:series? *)?|series? |t)({_CODES})\b')
_LEVEL = re.compile(r'\b(?:bepc|b e p c|troisieme|3 ?(?:eme|e|iem[e]?))\b')
_TRACK = re.compile(rf'({_CODES})')


def _normalize(value):
    raw = unicodedata.normalize('NFKD', value.lower()).encode('ascii', 'ignore').decode()
    return re.sub('[^a-z0-9]+', ' ', raw).strip()


def classify(path: str, text: str) -> tuple[str, list[str], str]:
    """Use path components and explicit document headings, never infer all series."""
    levels, tracks, subjects = set(), set(), set()
    path = re.sub(r'(?i)\.(pdf|docx?|dotx)$', '', path)
    components = re.split(r'[/\\]', path)
    header = text[:1200].splitlines()[:16]
    for i, raw in enumerate(components + header):
        in_path = i < len(components)
        label = _normalize(raw)
        if not label:
            continue
        if _LEVEL.search(label):
            levels.add('BEPC')
        if re.search(rf'\b{_BAC}\b', label):
            levels.add('BAC')
        codes = []
        for match in _CLASS.finditer(label):
            if re.match(rf' (?:et |ou )?(?:{_CODES})\b', label[match.end():]):
                raise ValueError('Plusieurs séries à confirmer')
            codes.append(match[1])
        if in_path and _TRACK.fullmatch(label):
            codes.append(label)
        if in_path:
            # F2, GC2 etc. can stand alone in a filename. Single letters cannot.
            codes.extend(re.findall(r'\b(gc2|[afg][1-4])\b', label))
        for code in codes:
            if code.upper() not in SERIES and code not in _GROUPS:
                raise ValueError('Série inconnue')
            tracks.add(tuple(_GROUPS.get(code, [code.upper()])))
        # Prose often mentions another subject. Only accept explicit headings.
        if (in_path or _MATCH.fullmatch(label) or
                re.match(r'^(?:epreuve|matiere|discipline|cours|devoir|examen|sujet|interrogation)\b', label)
                or _LEVEL.search(label) or _CLASS.search(label)):
            for match in _MATCH.finditer(label):
                if match[0] == 'ses' and label != 'ses' and 'SES' not in raw:
                    continue
                subjects.add(_LABELS[match.lastindex - 1])
    if tracks:
        levels.add('BAC')
    if len(levels) != 1 or len(tracks) != int('BAC' in levels):
        raise ValueError('Niveau ou série absent ou contradictoire')
    if len(subjects) != 1:
        raise ValueError('Matière absente ou contradictoire')
    return levels.pop(), list(next(iter(tracks), ())), subjects.pop()
