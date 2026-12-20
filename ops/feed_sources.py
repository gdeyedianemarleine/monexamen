"""Project MISSION workshops into a digital bank sheet without exporting the inbox."""
from hashlib import sha256
import re

from .bank import MARK, metadata
from .drive_lesson import SUBJECTS, _PRIVATE, _plain


def _label(value):
    if (not isinstance(value, str) or not value.strip() or len(value) > 1600
            or _PRIVATE.search(_plain(value))
            or re.search(r'<(?:[!?]|/?[A-Za-z][^<>]*>)|[\\\x00-\x08\u200b-\u200f\u202a-\u202e]|(?:^|\s)/(?:\w+/)+', value)):
        raise ValueError('Contenu non publiable')
    return value.strip()


def _sheet(lessons, digest, original):
    first = lessons[0]
    doc = first['content']
    subject, level, tracks = doc['subject'], doc['level'], sorted(first['series'])
    if subject not in SUBJECTS or len(set(tracks)) != len(tracks):
        raise ValueError('Matière ou série incorrecte')
    title, kind, year = _label(doc['title']), 'Cours', ''
    if original is not None:
        if (original['sha256'] != digest or original['level'] != level or
                sorted(original['series']) != tracks or original['subject'] != subject):
            raise ValueError('Le registre ne correspond pas au support')
        if original['kind'] in ('Devoir', 'Corrigé', 'Cours', 'Exercice'):
            kind = original['kind']
            title = _label(original['title'])
            if kind in ('Devoir', 'Corrigé'):
                year = original.get('year', '')
    row = metadata(dict(id=digest, title=title, kind=kind, level=level,
                        series=tracks, subject=subject, year=year))
    # Stable across workshop revisions and separate from the local OCR namespace.
    row.update(id=sha256(('mission-feed:' + digest).encode()).hexdigest()[:24],
               watermark=MARK, related=[], sections=[], quiz=[])
    for number, lesson in enumerate(lessons):
        content = lesson['content']
        key = lesson['id']
        if (not re.fullmatch('[a-f0-9]{32}', key) or key in row['related']
                or content['source'] != 'Atelier MISSION'
                or content['level'] != level or sorted(lesson['series']) != tracks
                or content['subject'] != subject):
            raise ValueError('Atelier incompatible ou en double')
        blocks = content['blocks']
        if [b['type'] for b in blocks] != ['text', 'card', 'choice', 'gap', 'summary']:
            raise ValueError('Atelier incomplet')
        intro, card, choice, _, summary = [b['data'] for b in blocks]
        parts = [_label(intro['text']), _label(card['text']), _label(card['answer'])]
        takeaway = _label(summary['text'])
        if takeaway != parts[0]:
            parts.append(takeaway)
        options, answer = choice['options'], choice['answer']
        if (not isinstance(options, list) or len(options) != 3
                or type(answer) is not int or not 0 <= answer < 3):
            raise ValueError('QCM invalide')
        # A generated conversion can legitimately have a seven-digit distractor.
        # Verify the arithmetic before formatting it as grouped thousands.
        if content['title'].startswith('Conversions de ') and all(
                re.fullmatch(r'[1-9]\d{0,6}', v) for v in options):
            n = min(map(int, options))
            if int(options[answer]) == n * 1000 and set(map(int, options)) == {n, n*1000, n*10000}:
                options = [f'{int(v):,}'.replace(',', ' ') for v in options]
        options = [_label(v) for v in options]
        if len(set(options)) != 3:
            raise ValueError('Choix en double')
        row['related'].append(key)
        row['sections'].append([_label(content['title']), '\n\n'.join(parts)])
        row['quiz'].append([number, _label(choice['text']), options, answer,
                            _label(choice['feedback'])])
    row.update(count=len(row['sections']), questions=len(row['quiz']))
    return row


def source(lessons: list[dict], digest: str, text: str, original: dict | None = None) -> dict:
    """Use only generated pedagogical fields and validated registry labels."""
    del text  # Raw OCR may contain private information even in an approved source.
    if not lessons or not isinstance(digest, str) or not re.fullmatch('[a-f0-9]{64}', digest):
        raise ValueError('Ateliers absents ou empreinte incorrecte')
    try:
        return _sheet(lessons, digest, original)
    except (KeyError, TypeError, IndexError) as exc:
        raise ValueError('Atelier ou registre invalide') from exc
