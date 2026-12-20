"""Exclusive to an ephemeral Android 15 emulator with the empty QA bank."""
import json
from pathlib import Path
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


def find(label, tap=False):
    for _ in range(10):
        time.sleep(1)
        shell('uiautomator', 'dump', '/sdcard/mission.xml')
        xml = shell('cat', '/sdcard/mission.xml')
        (OUT / 'last.xml').write_text(xml)
        nodes=list(ElementTree.fromstring(xml).iter('node'))
        if "Pixel Launcher isn't responding" in xml:
            wait=next((i for i in nodes if i.get('text')=='Wait'),None)
            if wait is not None:
                x,y,r,b=map(int,re.findall(r'\d+',wait.get('bounds')))
                shell('input','tap',str((x+r)//2),str((y+b)//2))
            continue
        for item in nodes:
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
    print(shell('am', 'start', '-W', '-n', APP+'/ci.missionbepcbac.mission_reader.MainActivity'))



assert subprocess.check_output(['adb','get-serialno']).decode().startswith('emulator-')
manifest=json.loads(Path('offline/bank-feed.json').read_text())
expected=manifest['sha256']
bank=json.loads(Path('offline',expected+'.json').read_bytes())
count=sum(row['level']=='BEPC' for row in bank['sources'])
report=[]


def check(ok, description):
    print(description,ok,flush=True)
    report.append(dict(test=description,ok=bool(ok)))
    (OUT/'checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
    if not ok:
        raise RuntimeError(description)


def radio(online):
    mode='disable' if online else 'enable'
    shell('cmd','connectivity','airplane-mode',mode)
    for network in ('wifi','data'):
        shell('svc',network,'enable' if online else 'disable')
    time.sleep(3)
    check(shell('cmd','connectivity','airplane-mode').strip()==mode+'d','Mode avion '+mode)


def library():
    find('cours · BEPC')
    screen('accueil')
    find('Profil',True)
    find('Banque pédagogique',True)


try:
    radio(False)
    launch()
    find('Classe de troisième',True)
    find('Enregistrer mon choix',True)
    library()
    find('Aucun résultat pour ces filtres')
    screen('01-banque-vide')
    check(True,'Aucune fiche au départ hors connexion')
    def job_state():
        return shell(f'cmd jobscheduler get-job-state {APP} 22701 2>&1 || true').strip()

    def registered():
        state=job_state()
        print('État du travail Android',state,flush=True)
        return any(x in state for x in ['waiting','active','pending','ready','user-stopped','backing-up','not-ready'])

    if not registered():
        shell('am','force-stop',APP)
        time.sleep(2)
        launch()
        find('cours · BEPC')
    jobs = shell('dumpsys','jobscheduler',APP)
    (OUT/'registration.txt').write_text(jobs)
    check(registered() or '22701' in jobs,'Tâche périodique enregistrée')
    shell('input','keyevent','HOME')
    time.sleep(4)
    shell('am','kill',APP)
    time.sleep(2)
    check(not shell('pidof '+APP+' || true').strip(),'Processus arrêté avant retour du réseau')
    radio(True)
    time.sleep(32)
    statuses = shell('dumpsys','jobscheduler',APP)
    (OUT/'online-jobs.txt').write_text('\n'.join(line for line in statuses.splitlines() if APP in line))
    if 'JOB #' in (OUT/'online-jobs.txt').read_text() and '/22702:' in (OUT/'online-jobs.txt').read_text():
        print('Contrôle supplémentaire avec le planificateur',flush=True)
        shell('cmd','jobscheduler','run','-f',APP,'22701')
        time.sleep(18)
    check(APP not in shell('dumpsys activity activities | grep mResumedActivity || true'),'Application restée en arrière-plan')
    radio(False)
    shell('am','force-stop',APP)
    launch()
    library()
    find(f'{count} résultats')
    screen('02-banque-hors-ligne')
    find('Frise de la création',True)
    find('Sommaire')
    screen('03-fiche')
    check(True,'Fiches reçues et ouvertes après redémarrage hors connexion')
finally:
    screen('fin')
    (OUT/'application.log').write_text(shell('logcat','-d','-s','flutter','AndroidRuntime','JobScheduler'))
    (OUT/'jobs.txt').write_text('\n'.join(line for line in shell('dumpsys','jobscheduler').splitlines() if APP in line))
