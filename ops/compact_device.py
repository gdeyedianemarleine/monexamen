"""Exercise the final Android package on an empty, network-disabled emulator."""
from pathlib import Path
import base64
import re
import subprocess
import time
from xml.etree import ElementTree

APP = 'ci.missionbepcbac.banque'
OUT = Path('evidence')
OUT.mkdir(exist_ok=True)


def shell(*args):
    return subprocess.check_output(['adb', 'shell', *args], timeout=20).decode()


def screen(label):
    (OUT / f'{label}.png').write_bytes(subprocess.check_output(['adb', 'exec-out', 'screencap', '-p']))


def swipe():
    shell('input', 'swipe', '360', '1200', '360', '500', '400')


def find(label, tap=False, scroll=False):
    start = time.monotonic()
    seen = []
    for turn in range(14):
        if scroll and turn:
            swipe()
        time.sleep(1)
        shell('uiautomator', 'dump', '/sdcard/mission.xml')
        xml = shell('cat', '/sdcard/mission.xml')
        (OUT / 'last.xml').write_text(xml)
        frozen = re.search(r'text="([^"]*)(?: isn|&#39;|’)[^"]*responding', xml)
        if frozen:
            # L’accueil de l’émulateur se fige parfois au démarrage. MISSION,
            # jamais : son propre blocage reste un échec.
            print('Programme figé :', frozen[1], flush=True)
            if 'MISSION' in frozen[1]:
                raise RuntimeError('L’application ne répond pas')
            wait = re.search(r'text="Wait".*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)
            if wait:
                x, y, r, b = map(int, wait.groups())
                shell('input', 'tap', str((x+r)//2), str((y+b)//2))
            continue
        seen = []
        for item in ElementTree.fromstring(xml).iter('node'):
            name = item.get('content-desc', '') + ' ' + item.get('text', '')
            seen.append(name.strip()[:90])
            if label.lower() not in name.lower():
                continue
            print(label, item.get('bounds'), f'{time.monotonic() - start:.0f} s', flush=True)
            if tap:
                x, y, r, b = map(int, re.findall(r'\d+', item.get('bounds')))
                shell('input', 'tap', str((x+r)//2), str((y+b)//2))
            return
    print('À l’écran :', [n for n in seen if n], flush=True)
    raise RuntimeError(f'Élément introuvable : {label}')


def launch():
    shell('am', 'force-stop', APP)
    print(shell('am', 'start', '-W', '-n', APP+'/ci.missionbepcbac.mission_reader.MainActivity'))


try:
    launch()
    find('Classe de troisième', True)
    find('Enregistrer mon choix', True)
    find('Ateliers')
    screen('accueil')
    find('Ateliers', True)
    find('Pourquoi un objet flotte-t-il')
    screen('ateliers')
    find('Pourquoi un objet flotte-t-il', True)
    find('Explication')
    find('Suivant', True)
    find('Retourner la carte', True)
    find('Une balle flotte')
    screen('carte')
    find('Suivant', True)
    find('Elle augmente', True)
    find('Bravo')
    screen('correction')
    launch()
    find('cours · BEPC')
    # Bibliothèque : ouvrir un livre et tourner une page.
    find('Explorer', True)
    find('Livre : Physique-Chimie')
    screen('bibliotheque')
    find('Livre : Physique-Chimie', True)
    find('Commencer la lecture', True)
    find('Ce que tu vas savoir faire')
    find('Continuer', True)
    find('Page 2 sur')
    screen('lecture')
    # Examen : la feuille s’ouvre et le temps tourne.
    launch()
    find('Explorer', True)
    find('Livre : Mathématiques', True)
    find('Composer un examen', True)
    find('Interrogation')
    find('Composer mon épreuve', True)
    find('Commencer l’épreuve', True, scroll=True)
    find('Question 1 sur')
    screen('examen')
    # Jeu tiré des livres.
    launch()
    find('Jeux', True)
    find('Entrer dans la salle de jeux', True)
    find('Jouer avec les livres', True, scroll=True)
    find('Le Grand Quiz', True, scroll=True)
    find('Commencer', True, scroll=True)
    find('Question 1 sur')
    screen('jeu')
finally:
    try:
        screen('fin')
        log = shell('logcat', '-d', '-s', 'flutter', 'AndroidRuntime:E')
        (OUT/'application.log').write_text(log)
        print(log[-3000:])
        # Les captures passent aussi par le journal, lisible sans l’archive.
        for shot in sorted(OUT.glob('*.png')):
            print(f'CAPTURE {shot.name} {base64.b64encode(shot.read_bytes()).decode()}')
    except subprocess.SubprocessError:
        print('Émulateur indisponible pour la capture finale.')
