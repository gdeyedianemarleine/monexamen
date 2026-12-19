"""Additional revision exercises. Never infer a visa from a curriculum reference."""
import json
import hashlib
from pathlib import Path
from approvals import digest
from live_catalog import valid_scope
from server import validate


def collection():
    from content import extension_dpfc, extension_series, partiel_pc, drive_bepc, drive_bac, drive_plus
    from content import spec_bati, spec_elec, spec_gestion, spec_humanites, spec_sciences, spec_langues
    from content import g_tertiaire, g_transversal, g_industrie
    from content.dpfc.complements import attach
    return attach(extension_dpfc.collection() + extension_series.collection()
            + partiel_pc.collection() + drive_bepc.collection() + drive_bac.collection() + drive_plus.collection()
            + spec_bati.collection() + spec_elec.collection() + spec_gestion.collection()
            + spec_humanites.collection() + spec_sciences.collection() + spec_langues.collection()
            + g_tertiaire.collection() + g_transversal.collection() + g_industrie.collection())


def manifest():
    output = {}
    for number, row in enumerate(collection(), 376):
        doc = row['content']
        validate(doc)
        key = digest(doc)
        if key in output:
            raise ValueError('Révision en double')
        meta = {'number': number, 'ref': row['ref']}
        if row.get('series'):
            meta['series'] = row['series']
        if not valid_scope(meta):
            raise ValueError('Série invalide')
        output[key] = meta
    return output


if __name__ == '__main__':
    path = Path(__file__).parent/'content/extension.json'
    data = manifest()
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n')
    print(len(data),hashlib.sha256(path.read_bytes()).hexdigest())
