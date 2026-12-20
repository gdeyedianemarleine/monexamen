"""Tests sans appareil, sans accès réseau ni clé."""
import contextlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import phone_bank as bank


class TestPhone(unittest.TestCase):
    def setUp(self):
        self.report = {'contrôles': [], 'réussi': False}
        self.pages = ['22 cours · BAC F1', '8 résultats · BAC F1', 'Sommaire · 1 / 9',
                      'Exercices Jeux Devoirs']
        self.outputs = {
            'get-state': 'device',
            'shell getprop ro.kernel.qemu': '0',
            'shell getprop ro.boot.qemu': '',
            'shell getprop ro.product.model': 'PRIVATE',
            'shell getprop ro.hardware': 'arm64',
            'shell getprop ro.build.version.sdk': '34',
            f'shell pm path {bank.APP}': f'package:/data/app/~~abc=/{bank.APP}-ID/base.apk',
            f'shell toybox sha256sum /data/app/~~abc=/{bank.APP}-ID/base.apk': bank.DIGEST + ' base.apk',
            'shell dumpsys activity activities': f'mResumedActivity: u0 {bank.APP}/.MainActivity',
            f'shell dumpsys jobscheduler {bank.APP}': f'  JOB #u0a209/22701: aa {bank.APP}/p.BankSyncJob',
        }

    def run_command(self, *args):
        command = ' '.join(args)
        if command == 'exec-out uiautomator dump /dev/tty':
            return (f'<hierarchy><node package="{bank.APP}" text="{self.pages.pop(0)}"/>'
                    f'<node package="other" text="22 cours · BAC F1"/>'
                    f'<node package="{bank.APP}" password="true" text="PRIVATE"/>'
                    '</hierarchy>UI hierarchy dumped')
        return self.outputs[command]  # Reject every command outside this read-only list.

    def guided(self):
        bank.check(self.report, True, run=self.run_command, prompt=lambda _: None)

    def test_complete(self):
        self.guided()
        self.assertTrue(self.report['réussi'])
        self.assertFalse(self.pages)
        self.assertNotIn('PRIVATE', json.dumps(self.report))
        self.assertNotIn('F1', json.dumps(self.report))

    def test_other_app_or_wrong_series(self):
        self.pages[0] = 'PRIVATE'
        with self.assertRaises(ValueError):
            self.guided()
        self.setUp()
        self.pages[1] = '2 résultats · BAC F2'
        with self.assertRaises(ValueError):
            self.guided()
        self.assertFalse(self.report['réussi'])

    def test_refuse_emulator_wrong_apk_and_missing_job(self):
        for key, value in [('shell getprop ro.boot.qemu', '1'),
                           ('shell toybox sha256sum', 'PRIVATE'),
                           ('shell dumpsys jobscheduler', 'JOB #u0a209/22702: BankSyncJob')]:
            name = next(n for n in self.outputs if n.startswith(key))
            with self.subTest(key), patch.dict(self.outputs, {name: value}), self.assertRaises(ValueError):
                self.guided()

    def test_report_never_overwritten_and_no_adb_diagnostics(self):
        with tempfile.TemporaryDirectory() as tmp:
            report = Path(tmp, 'qa.json')
            failure = subprocess.CalledProcessError(1, 'PRIVATE', stderr=b'PRIVATE')
            output = io.StringIO()
            with patch.object(sys, 'argv', ['bank', '--rapport', str(report)]), \
                    patch.object(subprocess, 'run', side_effect=failure), \
                    contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
                self.assertEqual(bank.main(), 1)
                self.assertNotIn('PRIVATE', report.read_text())
                before = report.read_bytes()
                self.assertEqual(bank.main(), 2)
                self.assertEqual(before, report.read_bytes())
                self.assertNotIn('PRIVATE', output.getvalue())


if __name__ == '__main__':
    unittest.main()
