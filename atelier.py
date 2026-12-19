"""Open a local copy of the supplied studio. No network credentials are bundled."""
import os
from pathlib import Path
import studio
import subprocess
import sys

if __name__ == "__main__":
    folder = Path(__file__).resolve().parent / 'bibliotheque-privee'
    if not (folder/'atelier.sqlite').is_file():
        raise SystemExit("Ouvrez le paquet Studio avec sa bibliothèque, ou lancez python studio.py pour un atelier vide.")
    os.environ['MISSION_LIBRARY']=str(folder)
    if '--sync' in sys.argv[1:]:
        subprocess.Popen([sys.executable, str(folder.parent/'collecte.py')], stdin=subprocess.DEVNULL)
    studio.main()
