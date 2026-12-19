"""Local studio archive import, including a real browser exercise if available."""

from contextlib import closing
from hashlib import sha256
import json
import os
from pathlib import Path
import secrets
import shutil
import sqlite3
import stat
import tempfile
import threading
import unittest
from unittest.mock import patch
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

import document_extract
import server
import source_bank
from test_document_extract import docx

try:
    from playwright.sync_api import sync_playwright
except ImportError:
    sync_playwright = None


def sample(kind):
    return dict(kind=kind, level="BAC", series="A1", subject="Anglais",
                path=f"BAC A1/{kind}.docx", sha256=sha256(kind.encode()).hexdigest(),
                title=kind + " 2023", reference=kind + " p. 1", pair="2023",
                text="Which month? | July | July is the seventh month." if kind=="Corrigé"
                else "Quel est le mois numéro sept ?")


class ImportTest(unittest.TestCase):
    def setUp(self):
        self.db = self.enterContext(closing(sqlite3.connect(":memory:")))
        self.db.row_factory = sqlite3.Row
        self.batch = dict(action="saveArchive", rights=True, reviewed=True, archive="Annales.zip",
                          items=[sample("Sujet"), sample("Corrigé")])

    def call(self, **payload):
        with self.db:
            return source_bank.handle(self.db, payload, ["Anglais", "Français"], [])

    def test_review_link_and_generate(self):
        keys = self.call(**self.batch)["ids"]
        self.assertEqual(len(keys),2)
        for mode in ("devoir","quiz","jeu","exercice"):
            content = self.call(action="generate", count=1, mode=mode, ids=keys)["content"]
            server.validate(content, strict=True)
            self.assertIn("Sujet p. 1", content["source"])
            self.assertIn("Corrigé p. 1", content["source"])
            self.assertIn("July", json.dumps(content))
        with self.assertRaisesRegex(ValueError, "déjà importé"):
            self.call(**self.batch)
        self.call(action="delete",id=keys[0])
        self.assertEqual(self.db.execute("SELECT count(*) FROM source_archive").fetchone()[0],1)

    def test_course_and_quiz_archive(self):
        rows = [dict(sample(k), pair="") for k in ("Cours", "Exercice", "Devoir", "Quiz")]
        with self.assertRaises(ValueError):
            self.call(**dict(self.batch, items=[sample("Quiz"), sample("Corrigé")]))
        response = self.call(**dict(self.batch, items=rows))
        self.assertEqual(len(response["ids"]), 4)
        self.assertEqual({s["kind"] for s in self.call(action="list")["sources"]
                          if s["id"] in response["ids"]}, {r["kind"] for r in rows})

    def test_studio_tracks(self):
        from extension_lessons import collection
        for item in collection():
            if item.get("series"):
                row = source_bank.describe("live:1:1", item["content"])
                self.assertEqual(row["series"], ", ".join(item["series"]))

    def test_batch_is_atomic(self):
        for invalid in ({"path":"../corrige.pdf"},{"path":"C:/a.pdf"},{"path":"folder/b.js"},
                        {"text":" "},{"sha256":sample("Sujet")["sha256"]},{"pair":"2022"},
                        {"kind":"Sujet"},{"subject":"Français"},{"series":"C"},{"path":"q\\a.pdf"}):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                self.call(**dict(self.batch,items=[sample("Sujet"),dict(sample("Corrigé"),**invalid)]))
        for attr in ("rights","reviewed"):
            with self.assertRaises(ValueError):
                self.call(**dict(self.batch,**{attr:False}))
        self.assertEqual(self.db.execute("SELECT count(*) FROM teaching_sources").fetchone()[0],0)

    def test_image_ocr_worker(self):
        with self.assertRaises(ValueError):
            document_extract.extract("objet.png", b"<svg/>")
        with self.assertRaises(ValueError):
            document_extract.extract("objet.webp", b"RIFF0000TEXT")
        if os.name != "posix":
            return
        with tempfile.TemporaryDirectory() as folder, patch.dict(os.environ,PATH=folder):
            tesseract=Path(folder,"tesseract")
            tesseract.write_text("""#!/bin/sh
if [ "$1" = "--list-langs" ]; then echo fra; exit; fi
test "$4" = fra && test "$1" = source.png && echo Sujet
""")
            tesseract.chmod(0o700)
            self.assertEqual(document_extract.extract("scan.png",b"\x89PNG\r\n\x1a\n"),"Sujet")

    @unittest.skipUnless(sync_playwright and shutil.which("chromium"),"Playwright et Chromium requis")
    def test_studio_large_zip(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        path=Path(folder,"Annales.zip")
        with ZipFile(path,"w") as z:
            with z.open("recueil.pdf","w") as huge:
                for _ in range(33):
                    huge.write(bytes(1024*1024))
            z.writestr("../sortie.docx",b"jamais lu")
            link=ZipInfo("lien.pdf")
            link.external_attr=(stat.S_IFLNK|0o777)<<16
            z.writestr(link,"autre.pdf")
            z.writestr("bombe.pdf",bytes(1024*1024),compress_type=ZIP_DEFLATED)
            for kind in ["Sujet","Corrigé"]:
                text=sample(kind)["text"]
                z.writestr(f"BAC A1/Anglais/{kind} 2023.docx",
                    docx(f"<document><p><t>{text}</t></p></document>"),compress_type=ZIP_DEFLATED)
        self.assertGreater(path.stat().st_size,32*1024*1024)
        token=secrets.token_hex(24)
        self.enterContext(patch.dict(os.environ,MISSION_MODE="local",MISSION_SUPERADMIN=token))
        self.enterContext(patch.object(server,"DB",str(Path(folder,"studio.sqlite"))))
        self.enterContext(patch.object(server,"budget",server.RequestBudget()))
        http=server.ThreadingHTTPServer(("127.0.0.1",0),server.Handler)
        threading.Thread(target=http.serve_forever,args=(.02,),daemon=True).start()
        self.addCleanup(http.server_close)
        self.addCleanup(http.shutdown)
        pw=self.enterContext(sync_playwright())
        browser=pw.chromium.launch(executable_path=shutil.which("chromium"))
        self.addCleanup(browser.close)
        page=browser.new_page(viewport={"width":390,"height":850})
        page.set_default_timeout(15000)
        errors,posts=[],[]
        page.on("pageerror",lambda error:errors.append(str(error)))
        page.on("request",lambda req:posts.append(req.post_data or "") if req.method=="POST" else None)
        page.goto(f"http://127.0.0.1:{http.server_port}/")
        classified = page.evaluate("""async () => {
          const {classify} = await import("./archive.js");
          return ["Cours maths TleF3", "Quiz BAC G1", "Exercices Tle G2",
            "Devoir TICE 3ème"].map(name => {
              const d = classify(name + ".docx", ["Mathématiques", "Informatique"]);
              return [d.kind, d.level, d.series, d.subject];
            });
        }""")
        self.assertEqual(classified, [
            ["Cours", "BAC", "F3", "Mathématiques"], ["Quiz", "BAC", "G1", ""],
            ["Exercice", "BAC", "G2", ""], ["Devoir", "BEPC", "3e", "Informatique"]])
        page.click("#login")
        page.fill("#key",token)
        page.click('dialog [value="ok"]')
        page.click("#bank-zip")
        page.locator('#bank-zip-file').set_input_files(path)
        page.click("#bank-zip-next")
        self.assertEqual(page.locator(".zip-list input:checked").count(),2)
        page.check("#bank-zip-rights")
        page.click("#bank-zip-prepare")
        page.wait_for_selector("#bank-zip-save")
        self.assertEqual(page.locator(".zip-doc").count(),2,page.locator(".zip-preview").inner_text())
        self.assertEqual(page.input_value("#bank-zip-track-0"),"A1")
        self.assertEqual(page.input_value("#bank-zip-subject-0"),"Anglais")
        self.assertEqual(page.input_value("#bank-zip-type-1"),"Corrigé")
        self.assertTrue(page.input_value("#bank-zip-pair-1"))
        self.assertTrue(page.evaluate("document.documentElement.scrollWidth <= innerWidth"))
        page.check("#bank-zip-reviewed")
        page.click("#bank-zip-save")
        self.assertEqual(page.input_value("#bank-count"),"1")
        with page.expect_response(lambda r:r.url.endswith("/api/sources")) as reply:
            page.click("#bank-generate")
        draft=reply.value.json()["content"]
        server.validate(draft)
        self.assertIn("July",json.dumps(draft))
        self.assertFalse(errors,errors)
        self.assertLess(sum(map(len,posts)),20000)
        self.assertEqual(sum(json.loads(p)["action"]=="extract" for p in posts),2)


if __name__=="__main__":
    unittest.main()
