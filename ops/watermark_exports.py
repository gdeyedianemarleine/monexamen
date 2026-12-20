"""Create a private, watermarked archive from approved teaching material.

Requires PyMuPDF 1.26. Word documents must have been rendered separately by the
private office worker. Supply its trusted PDF cache with --rendered, by source
SHA-256 or by the legacy class-v1 content hash. No source is opened for writing.
"""
import argparse
import hashlib
import html
import json
from pathlib import Path
import re
from tempfile import NamedTemporaryFile
import unicodedata
from zipfile import ZipFile, ZIP_DEFLATED

import fitz

ROOT = Path(__file__).resolve().parents[1]
STAMP = "MISSION BEPC & BAC"
FONT = "hebo"


def digest(data):
    return hashlib.sha256(data).hexdigest()


def private(path):
    p = path.resolve()
    if p.is_relative_to(ROOT):
        raise ValueError('Conserver les supports et leur export hors du dépôt')
    return p


def label(title):
    text = unicodedata.normalize('NFKD', title).encode('ascii', 'ignore').decode()
    return re.sub(r'[^A-Za-z0-9]+', '-', text).strip('-')[:90]


def imprint(page):
    # The rectangle exposed by PyMuPDF is rotated, insertion coordinates are not.
    center = (page.rect.tl + page.rect.br) * .5 * page.derotation_matrix
    width = fitz.get_text_length(STAMP, fontname=FONT, fontsize=1)
    size = min(46, page.rect.width * .69 / width, page.rect.height * .35 / width)
    start = center + fitz.Point(-width * size / 2, size * .33)
    page.wrap_contents()
    page.insert_text(start, STAMP, fontname=FONT, fontsize=size, color=(.18, .22, .50),
                     fill_opacity=.13, morph=(center, fitz.Matrix(page.rotation + 22)),
                     overlay=True)


def workshop_booklet(row, pack):
    # Independent, pre-written activities only. A restricted original is never
    # rendered, copied or amended. Its edition remains in the private inbox.
    doc = fitz.open()
    doc.set_metadata({'title': 'Ateliers indépendants · ' + row['subject'], 'author': STAMP})
    for lesson in pack:
        c = lesson['content']
        if c['subject'] != row['subject'] or c['level'] != row['level']:
            continue
        if row['series'] and not set(row['series']).issubset(lesson['series']):
            continue
        blocks = {b['type']: b['data'] for b in c['blocks']}
        q, gap = blocks['choice'], blocks['gap']
        parts = [('Atelier indépendant', c['title']), ('À retenir', blocks['text']['text']),
                 ('Exemple', blocks['card']['answer']), ('Question', q['text']),
                 ('Choix', ' · '.join(q['options'])), ('Application', gap['text']),
                 ('Correction', q['options'][q['answer']] + '. ' + q['feedback']),
                 ('Méthode', str(gap['answer']) + '. ' + gap['feedback'])]
        page = doc.new_page()
        body = ''.join(f'<h3>{html.escape(a)}</h3><p>{html.escape(b)}</p>' for a, b in parts)
        body += '<hr><p>Création MISSION. Le fichier source protégé est exclu de cet export.</p>'
        space, scale = page.insert_htmlbox(fitz.Rect(42, 38, 553, 804), body,
            css='h3 {color:#4936a9;margin-bottom:3pt;} p {margin-top:0;font-size:12pt;}',
            scale_low=.77)
        if space < 0:
            raise ValueError('Atelier trop long')
    if not len(doc):
        raise ValueError('Aucun atelier adapté au support exclu')
    return doc


def stamped(doc):
    if doc.needs_pass or not doc.permissions & fitz.PDF_PERM_MODIFY:
        raise ValueError('Modification du PDF interdite')
    for page in doc:
        imprint(page)
    data = doc.tobytes(garbage=1, deflate=True)
    # Require an actual overlay on each saved page, rather than relying on
    # document metadata. Existing content can contain fonts with no text map.
    expected = STAMP.encode('ascii').hex().encode('ascii')
    with fitz.open(stream=data, filetype='pdf') as check:
        if len(check) != len(doc) or check.metadata['author'] != doc.metadata['author']:
            raise ValueError('Pages ou auteur non conservés')
        for page in check:
            last = check.xref_stream(page.get_contents()[-1])
            if expected not in last.lower():
                raise ValueError(f'Filigrane absent de la page {page.number+1}')
    return data


def export(rows, files, rendered, output, pack):
    private(files)
    private(output)
    if output.exists():
        raise FileExistsError('Choisir un nouveau nom de sortie')
    if output.suffix.lower() != '.zip':
        raise ValueError('Archive ZIP attendue')
    rendered_files = {}
    for folder in rendered:
        for item in private(folder).glob('*.pdf'):
            if re.fullmatch('[a-f0-9]{64}', item.stem):
                rendered_files[item.stem] = item
            else:
                rendered_files[digest(b'class-v1' + private(item).read_bytes())] = item
    manifest = []
    with NamedTemporaryFile(dir=output.parent, delete=False) as tmp:
        tmp_path = Path(tmp.name)
    try:
        with ZipFile(tmp_path, 'w', compression=ZIP_DEFLATED, compresslevel=2) as archive:
            for n, row in enumerate(rows, 1):
                sha = row['sha256']
                if not re.fullmatch('[a-f0-9]{64}', sha):
                    raise ValueError('Empreinte invalide')
                candidates = [p for p in files.glob(sha+'.*')
                              if p.suffix.lower() in {'.pdf', '.docx', '.dotx', '.doc'}]
                if len(candidates) != 1 or digest(private(candidates[0]).read_bytes()) != sha:
                    raise ValueError('Source manquante ou non conforme : ' + sha)
                path = candidates[0]
                pdf = path if path.suffix == '.pdf' else rendered_files.get(sha, rendered_files.get(row['id']))
                if not pdf:
                    raise ValueError('Rendu Word absent : ' + sha)
                origin = fitz.open(private(pdf))
                mode = 'PDF' if pdf == path else 'Word rendu en PDF'
                initial = len(origin)
                title = row['title']
                if origin.needs_pass or not origin.permissions & fitz.PDF_PERM_MODIFY:
                    origin.close()
                    origin = workshop_booklet(row, pack)
                    title = 'Ateliers indépendants · ' + row['subject']
                    mode = 'Original protégé exclu · ateliers MISSION indépendants'
                with origin as doc:
                    path_out = '/'.join([label(row['level']), label(row['subject']),
                                         f'{n:03d}-{label(title)}.pdf'])
                    try:
                        data = stamped(doc)
                    except ValueError:
                        if mode.startswith('Original'):
                            raise
                        # Rebuild the page tree of damaged, editable files only.
                        # Read the untouched input again to avoid a second overlay.
                        with fitz.open(private(pdf)) as src, fitz.open() as fixed:
                            if src.needs_pass or not src.permissions & fitz.PDF_PERM_MODIFY:
                                raise
                            fixed.insert_pdf(src)
                            fixed.set_metadata(src.metadata)
                            fixed.set_toc(src.get_toc())
                            if len(fixed) != initial:
                                raise
                            data = stamped(fixed)
                            mode += ' · structure réparée'

                    archive.writestr(path_out, data)
                    manifest.append(dict(fichier=path_out, origine=sha, format=mode,
                                         pages_source=initial, pages_export=len(doc),
                                         sha256=digest(data)))
                if n % 10 == 0:
                    print(n, 'supports traités', flush=True)
            archive.writestr('Inventaire.json', json.dumps(manifest, ensure_ascii=False, indent=2))
            archive.writestr('Notice.txt', (
                'MISSION BEPC & BAC — Export privé du studio pédagogique\n'
                'Les numéros suivent le registre des supports. Le filigrane identifie la diffusion, '
                'sans modifier la titularité des droits des auteurs. Le classement est par examen et matière.\n'
                'Les supports protégés contre la modification sont exclus. Lorsqu’un original est exclu, '
                'une fiche indépendante est identifiée comme telle dans le nom et dans Inventaire.json.\n'
                'Ces copies peuvent contenir des données personnelles. Ne pas diffuser publiquement.\n'))
        with ZipFile(tmp_path) as archive:
            if archive.testzip() is not None or len(archive.namelist()) != len(rows)+2:
                raise ValueError('Archive non conforme')
        tmp_path.replace(output)
    finally:
        tmp_path.unlink(missing_ok=True)
    return manifest


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('files', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--rendered', action='append', type=Path, default=[])
    parser.add_argument('--manifest', type=Path, default=ROOT/'offline/drive_sources.json')
    parser.add_argument('--pack', type=Path, default=ROOT/'mobile/assets/workshops.json')
    args = parser.parse_args()
    rows = json.loads(args.manifest.read_bytes())
    pack = json.loads(args.pack.read_bytes())['lessons']
    result = export(rows, args.files, args.rendered, args.output, pack)
    print(len(result), 'fichiers', sum(r['pages_export'] for r in result), 'pages',
          sum(r['format'].startswith('Original') for r in result), 'originaux exclus')
