import io
import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZIP_DEFLATED, ZipFile

import document_extract as de


def docx(xml, extra=None):
    data = io.BytesIO()
    with ZipFile(data, "w", ZIP_DEFLATED) as archive:
        archive.writestr("word/document.xml", xml)
        if extra:
            archive.writestr(extra, "ignore")
    return data.getvalue()


def pdf():
    """A small text PDF with a valid cross-reference table."""
    body = b"BT /F1 18 Tf 30 100 Td (Examen BAC) Tj ET"
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] "
        b"/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        b"<< /Length %d >>\nstream\n" % len(body) + body + b"\nendstream",
    ]
    data = b"%PDF-1.4\n"
    table = b"xref\n0 6\n0000000000 65535 f \n"
    for i, obj in enumerate(objects, 1):
        table += b"%010d 00000 n \n" % len(data)
        data += b"%d 0 obj\n" % i + obj + b"\nendobj\n"
    return data + table + b"trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF" % len(data)


class DocumentTests(unittest.TestCase):
    def test_docx_text_and_paragraphs(self):
        raw = docx(
            '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
            '<w:body><w:p><w:r><w:t>École &amp; </w:t><w:t>famille</w:t></w:r></w:p>'
            '<w:p><w:t>1</w:t><w:tab/><w:t>2</w:t><w:br/><w:t>3</w:t></w:p>'
            '</w:body></w:document>', "word/media/picture.png"
        )
        self.assertEqual(de.extract("../../résumé.DOCX", raw), "École & famille\n1\t2\n3")

    def test_reject_bad_files(self):
        for filename, raw in (
            ("a.pdf", b""), ("a.pdf", b"x" * (de.MAX_BYTES + 1)),
            ("a.doc", pdf()), ("a.pdf.exe", pdf()), ("a.pdf", b"%PDF-1.7"),
            ("a.docx", b"PK\x03\x04truncated"),
            ("a.docx", docx("<document/>")),
            ("a.docx", docx("<document><t>z</t></document>", "../outside")),
            ("a.docx", docx("<document><t>z</t></document>", "word/vbaProject.bin")),
            ("a.docx", docx('<!DOCTYPE document [<!ENTITY x "abc">]>'
                            '<document><t>&x;</t></document>')),
            ("a.docx", docx("<document><t>" + "x" * 200000 + "</t></document>")),
        ):
            with self.subTest(filename=filename, size=len(raw)), self.assertRaises(ValueError):
                de.extract(filename, raw)

    @unittest.skipUnless(shutil.which("pdftotext"), "Poppler absent")
    def test_real_pdf(self):
        self.assertEqual(de.extract("sujet.pdf", pdf()), "Examen BAC")

    def test_tools_missing(self):
        with patch.dict(os.environ, {"PATH": ""}):
            with self.assertRaisesRegex(ValueError, "antiword"):
                de.extract("a.doc", bytes.fromhex("d0cf11e0a1b11ae1"))
            with self.assertRaisesRegex(ValueError, "pdftotext"):
                de.extract("a.pdf", pdf())

    @unittest.skipUnless(os.name == "posix", "Scripts de test POSIX")
    def test_scanned_page_and_timeout(self):
        with tempfile.TemporaryDirectory() as folder, patch.dict(
            os.environ, {"PATH": folder, "TESSDATA_PREFIX": "/langues", "SECRET": "privé"}
        ):
            def tool(name, command):
                target = Path(folder, name)
                target.write_text("#!/bin/sh\nset -e\n" + command + "\n")
                target.chmod(0o700)

            tool("pdftotext", "printf 'Texte\\f\\f'")
            tool("pdftoppm", 'test "$2" = "2" && : > scan.png')
            tool("tesseract", """
test -z "$SECRET"
test "$TESSDATA_PREFIX" = /langues
if [ "$1" = --list-langs ]; then
    printf 'eng\\nfra\\n'
else
    test "$4" = fra
    test -f scan.png
    printf 'Lecture'
fi""")
            self.assertEqual(de.extract("mix.pdf", pdf()), "Texte\n\nLecture")
            tool("pdftotext", "exec /bin/sleep 10")
            with patch.object(de, "TIMEOUT", 0.3), self.assertRaisesRegex(ValueError, "Délai"):
                de.extract("lent.pdf", pdf())


if __name__ == "__main__":
    unittest.main()
