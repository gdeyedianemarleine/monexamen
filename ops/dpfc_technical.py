"""Correspondances documentaires du complément technique, sans visa.

Les pages sont celles du PDF scanné indexé par la DPFC sous « TICE »,
« Secondaire ». La 3e commence p. 37. Le guide de la 3e commence p. 41.
Ni le chemin du PDF, ni sa date de création ne datent son entrée en vigueur.
Exécuter python -m ops.dpfc_technical --online pour vérifier le fichier actuel.
"""
from hashlib import sha256
from pathlib import Path
from urllib.request import urlopen

from approvals import digest
from .reinforcement import original

URL = 'https://dpfc-ci.net/wp-content/uploads/dpfc_fichiers/2017-2018/Programmes/TICE/programme-TICE.pdf'
SHA256 = '11f4f99a956c52b129171c01ab385e82be5f73580a45ae30353842b9be8385ca'
PAGES = 55

# Empreinte de chaque cours relu. Un titre similaire ou un autre niveau
# ne suffit pas à reproduire un constat documentaire.
_EVIDENCE = {
    532: ('38385033d5873327ce501ef7061f373fd8acedc4faa8a5a2f09e2fedf13c2a1d',
          'partiel', (38, 44),
          'TICE 3e, compétence 1. Le partage et l’accès à une ressource en réseau sont explicites. '
          'Le scénario de panne Internet prolonge la leçon. Le quiz ne vérifie pas la réalisation du partage.'),
    533: ('4a663bd47fbbcf1f873a771ea9949c472f998d01f1506c8c2edf27746363087b',
          'direct', (38, 44),
          'TICE 3e, compétence 1. Identifier les composants d’un réseau et le rôle de chaque équipement. '
          'Le cours illustre cette habileté avec un serveur, un commutateur et un routeur.'),
    534: ('47a5a4bd769eaf7bbf84500dd334b4a6a1af10d7bfca203d7084e276b46c3550',
          'partiel', (10, 17, 18),
          'Prérequis de 6e, TICE, compétence 3. Le guide distingue Internet et le Web et aborde les URL '
          'et le navigateur. Cette révision ne prouve pas une compétence spécifique du programme de 3e.'),
    535: ('1e857c9ecc78c80b06d077917d12003178dc96b794e3e0b1f102c64a7f798d6b',
          'direct', (39, 40, 47),
          'TICE 3e, compétence 2, leçons 5 et 6. Structure du diaporama, animation de contenus, '
          'effets et passage à la diapositive suivante. Prévoir aussi une réalisation sur logiciel.'),
}


def lookup(row):
    row = original(row)
    entry = _EVIDENCE.get(row.get('order'))
    doc = row.get('content')
    if (not entry or not isinstance(doc, dict) or doc.get('level') != 'BEPC'
            or doc.get('subject') != 'Informatique' or row.get('series', []) != []
            or row.get('id') != entry[0][:32] or digest(doc) != entry[0]):
        return None
    _, status, pages, topic = entry
    return dict(status=status, topic=topic, urls=[f'{URL}#page={page}' for page in pages], tracks=[])


def verify_pdf(path=None):
    if path is None:
        with urlopen(URL, timeout=40) as response:
            if response.geturl() != URL:
                raise ValueError('Adresse TICE modifiée')
            data = response.read(10 * 1024 * 1024)
    else:
        data = Path(path).read_bytes()
    if sha256(data).hexdigest() != SHA256:
        raise ValueError('Programme TICE modifié. Relire les pages avant mise à jour.')
    import fitz
    with fitz.open(stream=data, filetype='pdf') as document:
        if len(document) != PAGES:
            raise ValueError('Pagination TICE inattendue')
        return len(document)


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--online', action='store_true')
    mode.add_argument('--pdf', type=Path)
    args = parser.parse_args()
    print('Programme TICE vérifié,', verify_pdf(args.pdf), 'pages.')
