"""Local HTTPS test with an ephemeral certificate and fictitious review decision."""
from contextlib import closing
import io
import json
import os
from pathlib import Path
import secrets
import shutil
import ssl
import subprocess
import tempfile
import threading
from unittest.mock import patch

from playwright.sync_api import sync_playwright

import approvals
import server


class TestTLSHandler(server.Handler):
    def guard(self):
        # Test-only adapter for a TLS connection terminated inside this process.
        assert isinstance(self.connection, ssl.SSLSocket)
        self.headers["X-Forwarded-Proto"] = "https"
        super().guard()


def run(work):
    cert, key = work / "cert.pem", work / "private.pem"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-subj", "/CN=localhost", "-days", "1", "-keyout", key,
                    "-out", cert], stderr=subprocess.DEVNULL, check=True)
    tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    tls.load_cert_chain(cert, key)
    with server.ThreadingHTTPServer(("127.0.0.1", 0), TestTLSHandler) as service:
        service.socket = tls.wrap_socket(service.socket, server_side=True)
        origin = f"https://127.0.0.1:{service.server_port}"
        register = work / "review.csv"
        os.environ.update(MISSION_ORIGIN=origin, MISSION_MODE="controlled",
                          MISSION_AUTHOR=secrets.token_hex(24),
                          MISSION_REVIEWER=secrets.token_hex(24),
                          MISSION_DB=server.DB, MISSION_APPROVALS=str(register))
        server.validate_config()
        doc = json.loads((server.WEB / "example.json").read_text())
        doc["title"] = "Essai local de diffusion"
        buffer = io.StringIO()
        approvals.template([doc], buffer)
        register.write_text(buffer.getvalue())
        req = dict(id="", revision=0, note="", content=doc)
        for action, role in (("submit", "author"), ("publish", "reviewer")):
            with closing(server.connect()) as db, db:
                row = server.change(db, role, dict(req, action=action))
                req.update(id=row["id"], revision=row["revision"])
        threading.Thread(target=service.serve_forever, daemon=True).start()
        try:
            with sync_playwright() as pw:
                browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
                page = browser.new_page(ignore_https_errors=True)
                page.set_default_timeout(14000)
                errors = []
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.goto(origin + "/app/")
                page.locator("flt-semantics-placeholder").evaluate("e => e.click()")
                empty = page.get_by_text("Aucune leçon", exact=False).first
                empty.wait_for()
                register.write_text(buffer.getvalue().replace(
                    "A_RELIRE,,", "APPROUVE,TEST-LOCAL,2025-01-02"))
                refresh = page.get_by_role("button", name="Actualiser")
                refresh.click()
                page.get_by_text(doc["title"], exact=False).first.wait_for()
                register.write_text(buffer.getvalue())
                with page.expect_response("**/api/lessons") as seen:
                    refresh.click()
                assert seen.value.json() == {"role": None, "lessons": []}
                page.get_by_text(doc["title"], exact=False).first.wait_for(state="hidden")
                page.reload()
                page.locator("flt-semantics-placeholder").evaluate("e => e.click()")
                empty.wait_for()
                assert not errors, errors
                browser.close()
                print("HTTPS local · avant visa, après visa et après retrait vérifiés")
        finally:
            service.shutdown()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ), patch.object(
        server, "DB", str(Path(tmp) / "test.sqlite")
    ):
        run(Path(tmp))
