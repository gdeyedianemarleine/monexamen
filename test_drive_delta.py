from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch

from ops import drive_delta as delta


class Response(BytesIO):
    def __init__(self, data, version):
        super().__init__(data)
        self.headers = {'Content-Length': str(len(data))}
        if version:
            self.headers['ETag'] = version


class DriveDelta(TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.inbox = Path(tmp.name)
        self.folder = 'x' * 28
        self.key = 'k' * 25
        self.files = {self.key: ('Cours.pdf', b'%PDF-one', '1')}
        self.calls = []

    def view(self, url, limit):
        html = ''
        for k, (name, _, _) in self.files.items():
            href = f'https://docs.google.com/document/d/{k}/edit' if name == 'Online' else ''
            html += f'<div id="entry-{k}"><a href="{href}"><div class="flip-entry-title">{name}</div></a></div>'
        return html.encode()

    def download(self, key, method, doc):
        self.calls.append((key, method, doc))
        _, body, version = self.files[key]
        if isinstance(body, Exception):
            raise body
        return Response(body, version)

    def collect(self, skip=None):
        self.calls.clear()
        with patch.object(delta.drive_import, 'get', self.view), patch.object(delta, '_open', self.download):
            result = delta.collect(self.folder, self.inbox, skip=skip)
        self.assertEqual(result, json.loads((self.inbox / 'incoming.json').read_bytes()))
        return result

    def test_incremental(self):
        old = self.collect()
        self.assertEqual(self.collect(), old)
        self.assertEqual(self.calls, [(self.key, 'HEAD', False)])
        path = self.inbox / 'files' / (old[self.key]['sha256'] + '.pdf')
        path.write_bytes(b'%PDF-bad')
        self.collect()
        self.assertEqual(path.read_bytes(), b'%PDF-one')
        self.files[self.key] = ('Cours.pdf', b'%PDF-two', '2')
        new = self.collect()
        self.assertNotEqual(old, new)
        self.assertEqual(new[self.key]['sha256'], sha256(b'%PDF-two').hexdigest())
        self.files = {'z'*29: ('Devoir.txt', b'Un devoir', '1')}
        self.assertNotIn(self.key, self.collect())
        self.assertTrue(path.exists())

    def test_external_index_and_missing_version(self):
        snapshot = self.collect()
        with TemporaryDirectory() as folder:
            self.inbox = Path(folder)
            def seen(key, name, version):
                return snapshot[key]['version'] == version
            row = self.collect(seen)[self.key]
            self.assertEqual(row['status'], 'skipped')
            self.assertEqual(row['name'], 'Cours.pdf')
            self.assertEqual(row['version'], snapshot[self.key]['version'])
            self.assertEqual(self.calls, [(self.key, 'HEAD', False)])
            self.files[self.key] = ('Cours.pdf', b'%PDF-two', '')
            self.assertEqual(self.collect(seen)[self.key]['status'], 'review')
            self.assertEqual(self.calls[-1][1], 'GET')

    def test_errors_do_not_delete_previous_files(self):
        initial = self.collect()
        self.files.clear()
        with self.assertRaises(ValueError):
            self.collect()
        self.assertEqual(json.loads((self.inbox / 'incoming.json').read_bytes()), initial)
        self.files[self.key] = ('Cours.pdf', OSError('timeout'), '')
        self.assertEqual(self.collect()[self.key]['status'], 'unavailable')
        self.assertEqual(len(list((self.inbox / 'files').iterdir())), 1)
        self.files[self.key] = ('Cours.pdf', b'', '')
        self.assertEqual(self.collect()[self.key]['status'], 'unavailable')

    def test_formats_and_native_doc(self):
        self.files = {
            'a'*25: ('image.png', b'\x89PNG\r\n\x1a\n...', 'a'),
            'b'*25: ('photo.jpeg', b'\xff\xd8\xff...', 'b'),
            'c'*25: ('photo.jpg', b'\xff\xd8\xff...', 'c'),
            'd'*25: ('image.webp', b'RIFF0000WEBP...', 'd'),
            'e'*25: ('Online', b'PK\x03\x04...', ''),
            'f'*25: ('image.webp', b'RIFF0000WAV...', ''),
            'g'*25: ('notes.txt', b'<html>Sign in', ''),
            'h'*25: ('fichier.zip', b'PK', ''),
        }
        rows = self.collect()
        self.assertEqual([r['status'] for r in rows.values()],
                         ['review']*5 + ['unavailable']*2 + ['unsupported'])
        self.assertEqual(rows['e'*25]['name'], 'Online.docx')
        self.assertIn(('e'*25, 'GET', True), self.calls)
        with self.assertRaises(ValueError):
            delta._OnlyDocs().redirect_request(None, None, None, None, None, 'https://example.org/doc')

    def test_private_only(self):
        with self.assertRaises(ValueError):
            delta.collect(self.folder, delta.ROOT / 'public')

    def test_rename_and_deduplication(self):
        self.files['m'*22] = ('Second.pdf', b'%PDF-one', '1')
        first = self.collect()
        self.assertEqual(len(first), 2)
        self.assertEqual(len(list((self.inbox / 'files').iterdir())), 1)
        self.files[self.key] = ('Nouveau titre.pdf', b'%PDF-one', '1')
        latest = self.collect()
        self.assertEqual(latest[self.key]['name'], 'Nouveau titre.pdf')
        self.assertFalse(any(method == 'GET' for _, method, _ in self.calls))

    def test_head_not_supported_still_rechecks_file(self):
        self.collect()
        actual = self.download

        def get_only(key, method, doc):
            if method == 'HEAD':
                raise OSError('405')
            return actual(key, method, doc)

        self.download = get_only
        self.assertEqual(self.collect(lambda *args: True)[self.key]['status'], 'review')
        self.assertEqual(self.calls, [(self.key, 'GET', False)])
