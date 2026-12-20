"""Contrôler MISSION Banque 0.13 déjà installée sur un seul téléphone USB.

Python 3.9+ et adb dans le PATH. Sur le téléphone de recette, ouvrir MISSION
au premier plan, sans formulaire en cours. Utiliser de préférence un profil
fictif. Exemple de contrôle guidé, depuis la racine du dépôt

    python3 ops/phone_bank.py --guide --rapport recette.json

Le script ne touche pas l'écran, n'installe rien, ne lance ni n'arrête
l'application et ne change aucun réglage. Les vues sont lues en mémoire.
Le rapport ne contient ni texte extrait, ni capture, ni identifiant.
Pour vérifier l'usage hors connexion, répéter en mode avion choisi manuellement
après une première synchronisation. Le script n'atteste pas du réseau.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from xml.etree import ElementTree as ET

APP = 'ci.missionbepcbac.banque'
DIGEST = 'ceb40212f0b46f6e7a638764f55866cb121bfb6eb415d17f02e13ba6fec966e5'


def adb(*args):
    # -d refuses TCP and ambiguous USB selections. Never fall back to another device.
    result = subprocess.run(['adb', '-d', *args], capture_output=True, timeout=35, check=True)
    return result.stdout.decode('utf-8', errors='replace').strip()


def labels(run):
    # Avoid /sdcard files, logcat and screenshots, even on errors.
    raw = run('exec-out', 'uiautomator', 'dump', '/dev/tty')
    start = raw.find('<hierarchy')
    end = raw.rfind('</hierarchy>')
    if start < 0 or end <= start or len(raw) > 4_000_000:
        return ''
    nodes = ET.fromstring(raw[start:end + len('</hierarchy>')]).iter('node')
    return '\n'.join(node.get(key, '') for node in nodes
                     if node.get('package') == APP and node.get('password') != 'true'
                     for key in ('text', 'content-desc'))


def registered(text):
    return any(APP in line and '/22701:' in line and 'BankSyncJob' in line
               and line.strip().startswith('JOB #')
               for line in text.splitlines())


def check(report, guide=False, apk=None, run=adb, prompt=input):
    def require(name, valid):
        report['étape'] = name
        if not valid:
            raise ValueError
        report['contrôles'].append(name)

    if apk:
        report['étape'] = 'APK local 0.13'
        require(report['étape'], hashlib.sha256(apk.read_bytes()).hexdigest() == DIGEST)

    report['étape'] = 'Téléphone USB unique autorisé'
    require(report['étape'], run('get-state') == 'device')
    report['étape'] = 'Détection d’émulateur'
    def prop(name):
        return run('shell', 'getprop', name)

    require(report['étape'], all(prop(p) in ('', '0') for p in ('ro.kernel.qemu', 'ro.boot.qemu'))
            and prop('ro.hardware') not in ('', 'ranchu', 'goldfish', 'vbox86')
            and not re.search('emulator|sdk_gphone|generic|genymotion', prop('ro.product.model'), re.I))
    report['étape'] = 'Android 7 ou ultérieur'
    api = int(prop('ro.build.version.sdk'))
    require(report['étape'], 24 <= api < 100)
    report['api_android'] = api
    report['étape'] = 'APK déjà installé'
    path = run('shell', 'pm', 'path', APP)
    require(report['étape'], re.fullmatch(r'package:/data/app/[A-Za-z0-9_~./+=-]+/base\.apk', path)
            and '..' not in path and APP in path)
    report['étape'] = 'Empreinte exacte de l’APK privé 0.13'
    installed = run('shell', 'toybox', 'sha256sum', path[8:]).split()
    require(report['étape'], installed and installed[0] == DIGEST)
    report['étape'] = 'Application au premier plan'
    focus = run('shell', 'dumpsys', 'activity', 'activities')
    require(report['étape'], any('ResumedActivity' in line and APP + '/' in line
                                 for line in focus.splitlines()))
    report['étape'] = 'Tâche périodique 22701'
    require(report['étape'], registered(run('shell', 'dumpsys', 'jobscheduler', APP)))
    if guide:
        for name, instruction, pattern in (
            ('Accueil', 'Affichez l’accueil avec votre classe habituelle.',
             r'\b[1-9]\d* cours · (BEPC|BAC [A-Z][A-Z0-9]*)\b'),
            ('Banque', 'Ouvrez la banque pédagogique sans filtre.',
             r'\b[1-9]\d* résultats · (BEPC|BAC [A-Z][A-Z0-9]*)\b'),
            ('Fiche', 'Ouvrez une fiche avec activités et affichez Sommaire.',
             r'Sommaire · [1-9]\d* / [1-9]\d*'),
            ('Activités', 'Affichez les boutons Exercices, Jeux et Devoirs de cette fiche.',
             r'(?s)(?=.*Exercices)(?=.*Jeux)(?=.*Devoirs)'),
        ):
            report['étape'] = name
            prompt(instruction + ' Appuyez sur Entrée ici. ')
            match = re.search(pattern, labels(run))
            require(name, match)
            if name == 'Accueil':
                scope = match.group(1)
            if name == 'Banque':
                require('Même classe et série', scope == match.group(1))
    report.pop('étape')
    report['réussi'] = True


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--rapport', type=Path)
    parser.add_argument('--guide', action='store_true', help='Contrôler aussi le parcours sur écran.')
    parser.add_argument('--apk', type=Path, help='Vérifier également le fichier local, sans installation.')
    args = parser.parse_args()
    report = {'utc': datetime.now(timezone.utc).isoformat(), 'version': '0.13.0+14',
              'parcours_guidé': args.guide, 'réussi': False, 'contrôles': []}
    try:
        check(report, args.guide, args.apk)
    except (OSError, ValueError, subprocess.SubprocessError, EOFError, ET.ParseError, KeyboardInterrupt):
        pass  # Never include adb error text, device path or captured screen.
    text = json.dumps(report, ensure_ascii=False, indent=2)
    print(text)
    if args.rapport:
        try:
            with args.rapport.open('x', encoding='utf-8') as file:
                file.write(text + '\n')
        except OSError:
            print('Rapport non écrit. Choisissez un nouveau fichier accessible.', file=sys.stderr)
            return 2
    return 0 if report['réussi'] else 1


if __name__ == '__main__':
    sys.exit(main())
