"""Test navigateur isolé. Nécessite playwright et chromium."""

import os, secrets, tempfile, threading, shutil
from playwright.sync_api import sync_playwright
import server

with tempfile.TemporaryDirectory() as folder, sync_playwright() as playwright:
    server.DB = folder + "/test.sqlite"
    for role in server.ROLES:
        os.environ["MISSION_" + role.upper()] = secrets.token_hex()
    http = server.ThreadingHTTPServer(("127.0.0.1", 0), server.Handler)
    threading.Thread(target=http.serve_forever, daemon=True).start()
    browser = playwright.chromium.launch(executable_path=shutil.which("chromium"))
    page = browser.new_page()
    page.set_default_timeout(3500)
    errors = []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    page.goto("http://127.0.0.1:" + str(http.server_port))
    click = page.click

    def login(role):
        click("#login")
        page.fill("#key", os.environ["MISSION_" + role.upper()])
        click("dialog .primary")
        page.wait_for_selector('#login:text("Déconnexion")')

    page.on("dialog", lambda dialog: dialog.accept())
    login("author")
    click("#new")
    page.select_option("#kind", "boolean")
    click("#add")
    page.fill(".open textarea", "Un exemple ?")
    click(".open [data-act=up]")
    assert "Vrai ou faux" in page.inner_text(".open")
    with page.expect_file_chooser() as chooser:
        click("#import")
    chooser.value.set_files("web/example.json")
    page.wait_for_selector('[data-i="14"]')

    page.fill("[data-field=title]", "Proportions")
    click("#save")
    page.wait_for_selector('.pill:text("Brouillon")')
    click("#submit")
    page.wait_for_selector("#read0")
    click("#login")
    page.wait_for_selector('.list:text("Aucune")')
    login("reviewer")
    click("#read0")
    click("#publish")
    page.wait_for_selector('article p:text("Publié")')
    click("#login")
    page.wait_for_selector('#login:text-is("Connexion")')
    page.set_viewport_size({"width": 375, "height": 800})
    click("#read0")
    for _ in range(8):
        click("#next")
    page.fill("input[type=range]", "6")
    assert "1200" in page.inner_text("output")
    page.reload()
    click("#library")
    click("#read0")
    page.wait_for_selector("output")
    for _ in range(3):
        click("#next")
    click("#opt1")
    page.wait_for_selector(".correct")
    click("#next")
    page.fill("#response", " 10,0 ")
    click("#check")
    assert "3 / 3 pts" in page.inner_text("#preview")
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth")
    click("#samples")
    page.select_option("#exam", "BEPC")
    page.select_option("#subject", "Physique-Chimie")
    card = page.locator("article").filter(has_text="Loi d’Ohm et puissance")
    card.get_by_text("Étudier").click()
    for _ in range(6):
        click("#next")
    page.wait_for_selector(".mission-lab canvas")
    assert page.evaluate("document.documentElement.scrollWidth<=innerWidth")
    click("#back")
    card.get_by_text("Copier dans le studio").click()
    click('[data-i="6"] .name')
    page.select_option('[data-field="settings.model"]', "projectile")
    page.wait_for_selector('.mission-lab h4:text("Trajectoire")')
    click("#lab")
    for model in ["ohm", "derivative", "projectile", "lens", "foodweb"]:
        page.select_option("#experiment", model)
        page.wait_for_selector("#simulation canvas")
    assert not errors, errors
    browser.close()
    http.shutdown()
    print("Parcours validé")
