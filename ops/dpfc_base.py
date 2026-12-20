"""Documentary cross-check for the offline course catalogue. No publication or visas.

Run python -m ops.dpfc_base --online to recheck the actual PDF bytes and pagination.
The deterministic audit uses the repository's editorial mappings, not fuzzy matches.
"""
from collections import defaultdict
from hashlib import sha256
import json
from pathlib import Path
import re
from urllib.request import urlopen

from approvals import digest
from .dpfc_technical import lookup
from .reinforcement import original

CONTENT = Path(__file__).resolve().parents[1] / 'content'


def _read(name):
    return json.loads((CONTENT / (name + '.json')).read_bytes())


def verify_pdfs(folder=None, *, guides=False):
    """Use a local numbered PDF archive or verify the published files afresh."""
    import fitz

    def check(item):
        if folder is None:
            if not item['url'].startswith('https://dpfc-ci.net/'):
                raise ValueError('Adresse non officielle')
            with urlopen(item['url'], timeout=30) as response:
                data = response.read(32 * 1024 * 1024)
        else:
            name = 'guides' + item['id'][1:] if guides else item['id'][1:] + '.pdf'
            data = (Path(folder) / name).read_bytes()
        if sha256(data).hexdigest() != item['sha256']:
            raise ValueError('PDF modifié, vérifier ' + item['id'])
        with fitz.open(stream=data, filetype='pdf') as pdf:
            if len(pdf) != item['pages']:
                raise ValueError('Pagination modifiée, vérifier ' + item['id'])
            return item['id'], len(pdf)

    documents = _read('dpfc/base_guides')['guides'] if guides else _read('dpfc/sources')
    # PyMuPDF does not support simultaneous calls in worker threads.
    return dict(map(check, documents))


def _missing(reason):
    return dict(status='non_repere', topic=reason, urls=[], tracks=[])


def _technical(row):
    # docs/controle-technique.md distinguishes the METFPA yearbook (series
    # nomenclature only) from a subject-specific educational progression.
    tracks = row.get('series', [])
    if tracks == ['GC2']:
        return _missing('GC2 est un filtre transversal de mathématiques. Sigle et programme à confirmer, sans équivalence avec G2 ou F4.')
    if tracks == ['F']:
        return _missing('Appui transversal F. Aucun programme propre à ce filtre ne justifie une extension aux branches F1 à F4.')
    if not tracks:
        return _missing('Aucune progression d’informatique du niveau concerné dans les 19 documents DPFC indexés.')
    return _missing(f"{row['content']['subject']} en {tracks[0]}. L’annuaire METFPA 2022–2023, p. 17, confirme la série mais ne décrit pas les compétences. Référentiel de spécialité requis.")


def audit(rows):
    """Return evidence by ID. Tracks are explicit page scopes, never inferred subseries."""
    registry = {}
    for name in ('release', 'technical', 'extension'):
        registry.update(_read(name))
    sources = {s['id']: s for s in _read('dpfc/sources')}
    pages = defaultdict(list)
    for unit in _read('dpfc/progression'):
        src = sources[unit['source']]
        if (not src['url'].startswith('https://dpfc-ci.net/')
                or unit['url'] != src['url'] + '#page=' + str(unit['page'])
                or src['subject'] != unit['subject'] or not 1 <= unit['page'] <= src['pages']
                or (unit['scope'] == '3e') != (unit['level'] == 'BEPC')):
            raise ValueError('Progression incohérente ' + unit['id'])
        pages[unit['url'], unit['subject'], unit['level']].append(unit)
    guidebook = _read('dpfc/base_guides')
    guides = {g['id']: g for g in guidebook['guides']}
    alignment = {a['title']: a for a in _read('dpfc/alignment')}
    complements = _read('dpfc/complements')
    findings = {}
    for row in rows:
        row = original(row)
        key, doc = row['id'], row['content']
        if key in findings:
            raise ValueError('Identifiant en double')
        record = digest(doc)
        entry = registry.get(record)
        if (not entry or record[:32] != key or entry['ref'] != row.get('ref')
                or row.get('order') != entry['number']
                or row.get('series', []) != entry.get('series', [])):
            findings[key] = _missing('Contenu, série ou référence différents du registre. Nouvelle lecture nécessaire.')
            continue
        ref = entry['ref']
        if ref['status'] == 'revision':
            findings[key] = lookup(row) or _technical(row)
            continue
        urls = list(ref['urls'])
        # D01 pages 9 and 13 are earlier grades, outside the target index.
        if row['order'] in (103, 104):
            page = {103: 9, 104: 13}[row['order']]
            if doc['subject'] != 'Allemand' or urls != [sources['D01']['url'] + f'#page={page}']:
                findings[key] = _missing('Référence de prérequis non vérifiée.')
            else:
                findings[key] = dict(status='partiel', topic=ref['topic'], urls=urls, tracks=[])
            continue
        matched = [pages[url, doc['subject'], doc['level']] for url in urls]
        if not matched or not all(matched):
            findings[key] = _missing('Page, niveau ou discipline sans correspondance dans la progression.')
            continue
        units = [u for group in matched for u in group]
        expected = set(re.findall(r'D\d+-P\d+-\d+', doc['source'] + ' ' + ref['topic']))
        mapping = alignment.get(doc['title']) if row['order'] <= 52 else None
        extra = complements.get(str(row['order']))
        if mapping:
            expected.update(mapping['references'])
        if extra:
            expected.add(extra['unit'])
        if (expected - {u['id'] for u in units}
                or mapping and (mapping['status'] != ref['status'] or set(mapping['urls']) != set(urls))
                or extra and (extra['status'] != ref['status'] or extra['title'] != doc['title'])
                or 'page' in ref and any(u['page'] != ref['page'] for u in units)):
            findings[key] = _missing('Écart entre la fiche, les groupes de compétences et la pagination.')
            continue
        tracks = {t for u in units if u['scope'].startswith('Tle ') for t in u['scope'][4:].split('-')}
        active = set(row.get('series', []))
        status = 'direct' if ref['status'] == 'direct' else 'partiel'
        topic = ref['topic']
        if active - tracks:
            status = 'partiel'
            topic += ' La page publiée ne distingue pas les séries ' + ' et '.join(sorted(active - tracks)) + '.'
        # Only add evidence tied to this exact content. Earlier guides may clarify
        # a skill, but a sample class in a scenario never widens the series.
        match = guidebook['matches'].get(str(row['order']))
        if match and match['id'] == key:
            src = guides[match['guide']]
            if (not src['url'].startswith('https://dpfc-ci.net/') or not match['pages']
                    or not all(1 <= p <= src['pages'] for p in match['pages'])):
                raise ValueError('Page du guide non vérifiable')
            urls.extend(src['url'] + f'#page={p}' for p in match['pages'])
            if match['direct'] and not active - tracks:
                status = 'direct'
                topic = match['note']
            elif match['note']:
                topic += ' ' + match['note']
        if doc['level'] == 'BAC' and not tracks:
            topic += ' La page de terminale ne distingue pas les séries.'
        findings[key] = dict(status=status, topic=topic, urls=urls,
                             tracks=sorted(tracks & active if active else tracks))
    return findings


if __name__ == '__main__':
    import argparse
    cli = argparse.ArgumentParser(description=__doc__)
    choice = cli.add_mutually_exclusive_group(required=True)
    choice.add_argument('--online', action='store_true')
    choice.add_argument('--folder', type=Path)
    cli.add_argument('--guides', action='store_true', help='Contrôler les programmes et guides complémentaires')
    args = cli.parse_args()
    print(json.dumps(verify_pdfs(args.folder, guides=args.guides)))
