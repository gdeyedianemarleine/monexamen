"""Run local Chromium validation without an external server or real user files."""
import base64
import shutil
import subprocess
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MOBILE = Path(__file__).resolve().parents[1]


def main():
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as playwright:
        script = Path(tmp) / 'media.js'
        subprocess.run(
            ['dart','compile','js','test/media_import_browser.dart','-o',str(script)],
            cwd=MOBILE, check=True,
        )
        browser = playwright.chromium.launch(executable_path=shutil.which('chromium'))
        page = browser.new_page()
        page.set_default_timeout(4000)
        page.route('**/*', lambda route: route.fulfill(content_type='text/html',
            body='<button onclick="selectPhoto()">photo</button><button onclick="selectText()">text</button>'))
        page.goto('http://127.0.0.1/')
        requests = []
        page.on('request',lambda req:requests.append(req.url))
        errors = []
        page.on('pageerror',lambda error:errors.append(str(error)))
        page.add_script_tag(path=script)
        png = base64.b64decode(page.evaluate("""() => {
          const c=document.createElement('canvas');c.width=120;c.height=80;
          const ctx=c.getContext('2d');ctx.fillStyle='red';ctx.fillRect(0,0,60,80);
          ctx.fillStyle='lime';ctx.fillRect(60,0,60,80);return c.toDataURL().split(',')[1];
        }"""))

        def check(button, name, content, expected):
            with page.expect_console_message() as msg:
                with page.expect_file_chooser() as picker:
                    page.get_by_text(button).click()
                picker.value.set_files({'name':name, 'mimeType':'image/png' if button=='photo' else 'text/plain','buffer':content})
            assert msg.value.text == expected, (msg.value.text,expected)
            assert not errors and not requests, (errors,requests)

        page.evaluate('window.TextDetector=undefined')
        check('photo','lecon.png',png,'manual')
        # Native OCR output is simulated. Canvas, file input, rotation and crop are real.
        page.evaluate("""() => {
          window.TextDetector=class {
            async detect(canvas) {
              const color=canvas.getContext('2d').getImageData(20,20,1,1).data;
              return [{rawValue:canvas.width+'x'+canvas.height},{rawValue:color[1]===255?'vert':'rouge'}];
            }
          }
        }""")
        check('photo','lecon.png',png,'80x60\nvert')
        check('photo','invalide.png',b'<svg>invalid file</svg>','invalid')
        check('text','texte.txt','énoncé'.encode(),'énoncé')
        check('text','texte.txt',b'a'*65537,'invalid')
        check('text','texte.txt',b'\xff\x82','invalid')
        browser.close()
        print('6 local media checks passed')


if __name__ == '__main__':
    main()
