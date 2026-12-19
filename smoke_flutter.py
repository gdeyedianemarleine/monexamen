"""Valider la compilation Flutter Web sur le serveur local dans Chromium."""

import shutil
import tempfile
import threading
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

import server


def check_web():
    build = Path(__file__).parent / "mobile/build/web"
    assert (build / "main.dart.js").is_file(), "Compiler Flutter Web avant ce test"
    with tempfile.TemporaryDirectory() as temp, sync_playwright() as playwright:
        server.DB = str(Path(temp) / "web.sqlite")
        with server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler) as http:
            threading.Thread(target=http.serve_forever, daemon=True).start()
            browser = playwright.chromium.launch(
                executable_path=shutil.which("chromium")
            )
            try:
                page = browser.new_page(viewport={"width": 390, "height": 844})
                page.set_default_timeout(20000)
                errors = []
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.on(
                    "response",
                    lambda response: (
                        errors.append((response.status, urlsplit(response.url).path))
                        if response.status >= 400
                        else None
                    ),
                )
                page.goto(f"http://127.0.0.1:{http.server_port}/app/")
                page.locator("flt-semantics-placeholder").evaluate("e => e.click()")
                page.get_by_role("button", name="Laboratoire").click()
                page.get_by_role("checkbox", name="Dérivée et tangente").wait_for()
                page.get_by_role("button", name="Animer").click()
                page.get_by_role("button", name="Pause").click()
                assert not errors, errors
                print("Flutter Web · répertoire et laboratoire accessibles")
            finally:
                browser.close()
                http.shutdown()


if __name__ == "__main__":
    check_web()
