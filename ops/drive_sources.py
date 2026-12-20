"""Assemble private interactive-course inputs from the controlled Drive inbox.

Only the catalogue and fingerprints belong in Git. Neither Drive paths nor student
information are part of the generated metadata. Text remains private until review.
"""
import argparse
from collections import Counter
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import sys
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / 'offline' / 'drive_sources.json'
SERIES = {'A', 'A1', 'A2', 'B', 'C', 'D', 'E', 'F', 'F1', 'F2', 'F3', 'F4', 'G1', 'G2', 'GC2'}
FIELDS = ('id', 'title', 'level', 'subject', 'series', 'kind', 'sha256')
MAX_BYTES = 64 * 1024 * 1024


def registry(path=REGISTRY):
    rows = json.loads(path.read_text(encoding='utf-8'))
    ids, hashes = set(), set()
    if not isinstance(rows, list) or not rows:
        raise ValueError('Registre vide ou illisible')
    for r in rows:
        if (not isinstance(r, dict) or not set(FIELDS).issubset(r)
                or not all(isinstance(r[k], str) and r[k].strip() for k in FIELDS if k != 'series')
                or not all(re.fullmatch('[0-9a-f]{64}', r[k]) for k in ('id', 'sha256'))
                or r['id'] in ids or r['sha256'] in hashes
                or not isinstance(r.get('archive', False), bool)):
            raise ValueError('Métadonnées invalides ou source en double')
        tracks = r['series']
        if (not isinstance(tracks, list) or not all(isinstance(s, str) and s in SERIES for s in tracks)
                or len(set(tracks)) != len(tracks) or r['level'] not in {'BEPC', 'BAC'}
                or bool(tracks) != (r['level'] == 'BAC')):
            raise ValueError('Niveau ou série incohérents pour ' + r['id'])
        ids.add(r['id'])
        hashes.add(r['sha256'])
    return rows


def private(path):
    if path.resolve().is_relative_to(ROOT):
        raise ValueError('Conserver les données privées en dehors du dépôt')
    return path


def text_of(row, curated, raw, data):
    # Prefer transcription bound to original bytes. Legacy IDs from the initial
    # conversion are valid only for a known transcription of that same version.
    digest = row['sha256']
    for folder in curated:
        candidate = folder / (digest + '.txt')
        if candidate.is_file():
            return private(candidate).read_text(encoding='utf-8').strip()
    for folder in curated:
        legacy = folder / (row['id'] + '.txt')
        if row.get('legacyTextSha256') and legacy.is_file():
            text = private(legacy).read_text(encoding='utf-8').strip()
            if sha256(text.encode()).hexdigest() != row['legacyTextSha256']:
                raise ValueError('Transcription ancienne modifiée, utiliser le SHA du fichier source')
            return text
    # Reuse the sandboxed extractor and its page, size and OCR limits.
    if str(ROOT) not in sys.path:
        sys.path.insert(0, str(ROOT))
    from document_extract import extract
    return extract(raw.name, data).strip()


def build(inbox, destination, *, manifest=REGISTRY, curated=()):
    """Produce a complete snapshot or leave the previous snapshot untouched."""
    private(inbox)
    private(destination)
    if destination.resolve().is_relative_to(inbox.resolve()):
        raise ValueError('Placer la sortie hors de la boîte de réception')
    entries = json.loads(private(inbox / 'incoming.json').read_text(encoding='utf-8'))
    statuses = Counter(r.get('status') for r in entries.values())
    active = {r['sha256'] for r in entries.values() if r.get('status') == 'review'}
    sources = registry(manifest)
    reviewed = {row['sha256'] for row in sources}
    print('Boîte privée', dict(statuses), 'Empreintes hors registre', len(active - reviewed))
    folders = [inbox / 'curated', *curated]
    result, errors = [], []
    for row in sources:
        digest = row['sha256']
        try:
            # drive_import skips ZIPs. Only individually reviewed children
            # extracted by the studio may be used from a package.
            if digest not in active and not row.get('archive'):
                raise ValueError('Source absente de la dernière synchronisation')
            paths = [p for p in (inbox / 'files').glob(digest + '.*')
                     if p.suffix in {'.pdf', '.doc', '.docx', '.dotx'} and p.is_file()]
            if not paths or private(paths[0]).stat().st_size > MAX_BYTES:
                raise ValueError('Fichier manquant ou trop gros')
            data = paths[0].read_bytes()
            if sha256(data).hexdigest() != digest:
                raise ValueError('Empreinte inattendue')
            text = text_of(row, folders, paths[0], data)
            if not text or not any(c.isalpha() for c in text):
                raise ValueError('Transcription illisible')
            result.append({**{k: row[k] for k in FIELDS}, 'text': text})
        except (ValueError, OSError) as exc:
            errors.append(f'{digest[:12]} · {exc if isinstance(exc, ValueError) else "Lecture impossible"}')
    if errors:
        raise ValueError('Mise à jour suspendue. Contrôler les sources suivantes.\n' + '\n'.join(errors))
    destination.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with NamedTemporaryFile('w', dir=destination.parent, encoding='utf-8', delete=False) as stream:
        temporary = Path(stream.name)
        try:
            json.dump(result, stream, ensure_ascii=False)
            stream.flush()
            os.fsync(stream.fileno())
            stream.close()
            temporary.replace(destination)
        finally:
            temporary.unlink(missing_ok=True)
    print('Textes prêts pour le studio', len(result), dict(Counter(r['level'] for r in result)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('inbox', type=Path)
    parser.add_argument('destination', type=Path)
    parser.add_argument('--registry', type=Path, default=REGISTRY)
    parser.add_argument('--curated', type=Path, action='append', default=[])
    args = parser.parse_args()
    os.umask(0o077)
    try:
        build(args.inbox, args.destination, manifest=args.registry, curated=args.curated)
    except (ValueError, OSError) as exc:
        raise SystemExit(str(exc)) from None


if __name__ == '__main__':
    main()
