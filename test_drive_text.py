import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

from ops import drive_text as dt
from test_document_extract import docx, pdf


class DriveTextTests(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.root = Path(d.name)

    def file(self, name, data):
        path = self.root / name
        path.write_bytes(data)
        return path

    def test_word_and_unicode(self):
        source = docx('<document><p><t>Examen</t></p><p><t>Énergie</t></p></document>')
        for ext in ('docx', 'DOTX'):
            self.assertEqual(dt.extract(self.file('support.' + ext, source)), 'Examen\nÉnergie')
        self.assertEqual(dt.extract(self.file('support.txt', b'\xef\xbb\xbfQuiz')), 'Quiz')

    def test_rejects_bad_sources(self):
        for suffix, content in [('png', b''), ('jpeg', b'abc'), ('txt', b'a\x00b'),
                                ('docx', docx('<document><t>X</t></document>', 'word/vbaProject.bin')),
                                ('docx', docx('<!DOCTYPE document><document><t>X</t></document>')),
                                ('pdf', b'not a pdf'), ('webp', b'RIFF0000JPEG')]:
            with self.subTest(suffix=suffix), self.assertRaises(ValueError):
                dt.extract(self.file('support.' + suffix, content))
        symlink = self.root / 'link.txt'
        symlink.symlink_to(self.file('safe.txt', b'text'))
        with self.assertRaises(ValueError):
            dt.extract(symlink)

    @unittest.skipUnless(shutil.which('pdfinfo') and shutil.which('pdftotext'), 'Poppler absent')
    def test_pdf(self):
        self.assertEqual(dt.extract(self.file('examen.PDF', pdf())), 'Examen BAC')

    def tool(self, name, action):
        self.file(name, ('#!/bin/sh\nset -e\n' + action + '\n').encode()).chmod(0o700)

    def test_ocr_and_legacy_word(self):
        self.tool('pdfinfo', "echo 'Pages: 2'")
        self.tool('pdftotext', r"printf 'Examen BEPC\f2\f'")
        self.tool('pdftoppm', 'test "$2" = 2 && : > page.png')
        self.tool('antiword', "echo Document")
        self.tool('tesseract', '''test -z "$PRIVATE_TOKEN"
if [ "$1" = --list-langs ]; then
  echo fra
else
  test "$4" = fra
  test -f "$1"
  echo "Texte reconnu"
fi''')
        with patch.dict(os.environ, PATH=str(self.root), PRIVATE_TOKEN='privé'):
            self.assertEqual(dt.extract(self.file('test.doc', dt.MAGIC['.doc'])), 'Document')
            self.assertEqual(dt.extract(self.file('test.jpg', dt.MAGIC['.jpg'])), 'Texte reconnu')
            self.assertEqual(dt.extract(self.file('test.pdf', pdf())), 'Examen BEPC\fTexte reconnu')
            self.tool('pdfinfo', "echo 'Pages: 1201'")
            with self.assertRaises(ValueError):
                dt.extract(self.root/'test.pdf')
            self.tool('pdfinfo', 'exec /bin/sleep 10')
            with patch.object(dt, 'TIMEOUT', .3), self.assertRaisesRegex(ValueError, 'Délai'):
                dt.extract(self.root/'test.pdf')
