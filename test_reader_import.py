import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from ops.import_documents import INDEX, check_url, references, get_file
from ops.index_studio import sections


class ReaderImport(unittest.TestCase):
    def test_every_document_page(self):
        index = json.loads(INDEX.read_text())
        needed = references()
        self.assertEqual(index.keys(),needed.keys())
        for src in json.loads(Path('content/dpfc/sources.json').read_text()):
            self.assertEqual(index[src['url']],{'id':src['sha256'],'pages':src['pages']})
        for u,meta in index.items():
            self.assertRegex(meta['id'],r'^[0-9a-f]{64}$')
            self.assertTrue(needed[u]<=meta['pages']<=500)
        pages = {x['id']:x['pages'] for x in index.values()}
        for _,key,start,end in sections(index):
            self.assertTrue(1<=start<=end<=pages[key])

    def test_reject_untrusted_redirect_or_content(self):
        for url in ('http://dpfc-ci.net/lesson.pdf','https://localhost/book.pdf',
                    'https://dpfc-ci.net@example.com/lesson.pdf','https://dpfc-ci.net/redirect?file=.pdf',
                    'https://dpfc-ci.net/page.html','https://dpfc-ci.net:55/file'):
            with self.assertRaises(ValueError):
                check_url(url)
        url='https://dpfc-ci.net/lesson.pdf'
        key=hashlib.sha256(url.encode()).hexdigest()
        data=b'%PDF-1.4 previously checked'
        with tempfile.TemporaryDirectory() as root:
            path=Path(root)/key
            path.write_bytes(data)
            expected=hashlib.sha256(data).hexdigest()
            with patch('urllib.request.build_opener') as mocked:
                self.assertEqual(get_file(url,path.parent,expected,False),path)
                mocked.assert_not_called()
                mocked.return_value.open.return_value.__enter__.return_value.read.return_value=b'%PDF-1.4 changed'
                with self.assertRaises(ValueError):
                    get_file(url,path.parent,expected,True)
                self.assertEqual(path.read_bytes(),data)
