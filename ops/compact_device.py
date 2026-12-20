"""Exercise the final Android package on an empty, network-disabled emulator."""
from pathlib import Path
import re
import subprocess
import time
from xml.etree import ElementTree

APP = 'ci.missionbepcbac.compacte'
OUT = Path('evidence')
OUT.mkdir(exist_ok=True)


def shell(*args):
    return subprocess.check_output(['adb', 'shell', *args], timeout=20).decode()


def screen(label):
    (OUT / f'{label}.png').write_bytes(subprocess.check_output(['adb', 'exec-out', 'screencap', '-p']))


def find(label, tap=False):
    for _ in range(6):
        time.sleep(1)
        shell('uiautomator', 'dump', '/sdcard/mission.xml')
        xml = shell('cat', '/sdcard/mission.xml')
        (OUT / 'last.xml').write_text(xml)
        for item in ElementTree.fromstring(xml).iter('node'):
            name = item.get('content-desc', '') + ' ' + item.get('text', '')
            if label.lower() not in name.lower():
                continue
            print(label, item.get('bounds'), flush=True)
            if tap:
                x, y, r, b = map(int, re.findall(r'\d+', item.get('bounds')))
                shell('input', 'tap', str((x+r)//2), str((y+b)//2))
            return
    raise RuntimeError(f'Élément introuvable : {label}')


def launch():
    shell('am', 'force-stop', APP)
    print(shell('am', 'start', '-W', '-n', APP+'/ci.missionbepcbac.mission_reader.MainActivity'))


try:
    launch()
    find('Classe de troisième', True)
    find('Enregistrer mon choix', True)
    find('Documents')
    screen('accueil')
    launch()
    find('Documents', True)
    find('338 documents')
    find('Hier und jetzt', True)
    find('page numérisée 1 sur 8')
    find('Page suivante', True)
    find('page numérisée 2 sur 8')
    screen('lecture')
finally:
    screen('fin')
    (OUT/'application.log').write_text(shell('logcat', '-d', '-s', 'flutter', 'AndroidRuntime'))
