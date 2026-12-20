"""Documentary cross-check for the offline course catalogue. No publication or visas.

Run python -m ops.dpfc_base --online to recheck the actual PDF bytes and pagination.
The deterministic audit uses the repository's editorial mappings, not fuzzy matches.
"""
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
from pathlib import Path
import re
from urllib.request import urlopen

from approvals import digest

CONTENT = Path(__file__).resolve().parents[1] / 'content'


def _read(name):
    return json.loads((CONTENT / (name + '.json')).read_bytes())


def verify_pdfs(folder=None):
    """Use a local numbered PDF archive or verify the published files afresh."""
    import fitz

    def check(item):
        if folder is None:
            if not item['url'].startswith('https://dpfc-ci.net/'):
                raise ValueError('Adresse non officielle')
            with urlopen(item['url'], timeout=30) as response:
                data = response.read(32 * 1024 * 1024)
        else:
            data = (Path(folder) / (item['id'][1:] + '.pdf')).read_bytes()
        if sha256(data).hexdigest() != item['sha256']:
            raise ValueError('PDF modifié, vérifier ' + item['id'])
        with fitz.open(stream=data, filetype='pdf') as pdf:
            if len(pdf) != item['pages']:
                raise ValueError('Pagination modifiée, vérifier ' + item['id'])
            return item['id'], len(pdf)

    with ThreadPoolExecutor(4) as pool:
        return dict(pool.map(check, _read('dpfc/sources')))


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
    alignment = {a['title']: a for a in _read('dpfc/alignment')}
    complements = _read('dpfc/complements')
    findings = {}
    for row in rows:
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
            findings[key] = _technical(row)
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
        if row['order'] == 12:
            # Source p. 13 concerns cell energy. Photosynthesis is on p. 10.
            urls.append(sources['D19']['url'] + '#page=10')
        findings[key] = dict(status=status, topic=topic, urls=urls,
                             tracks=sorted(tracks & active if active else tracks))
    return findings


if __name__ == '__main__':
    import argparse
    cli = argparse.ArgumentParser(description=__doc__)
    choice = cli.add_mutually_exclusive_group(required=True)
    choice.add_argument('--online', action='store_true')
    choice.add_argument('--folder', type=Path)
    print(json.dumps(verify_pdfs(cli.parse_args().folder)))
