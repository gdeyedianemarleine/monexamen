"""Browser acceptance test for a locally built file, using Playwright and Chromium."""
from pathlib import Path
import shutil
import sys
from playwright.sync_api import sync_playwright

with sync_playwright() as playwright:
    browser = playwright.chromium.launch(executable_path=shutil.which("chromium"))
    ctx = browser.new_context(offline=True, viewport={"width": 360, "height": 780})
    page = ctx.new_page()
    page.set_default_timeout(4000)
    errors, requests = [], []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    page.on("request", lambda req: requests.append(req.url))
    uri = 'https://offline.invalid/'
    ctx.route(uri, lambda route: route.fulfill(path=Path(sys.argv[1]).resolve(), content_type='text/html'))
    page.goto(uri)
    assert page.locator('.card').count() == 12, errors
    page.select_option('#level', 'BAC')
    page.select_option('#series', 'GC2')
    page.select_option('#subject', 'Mathématiques')
    page.fill('#query', 'dénominateur')
    page.locator('[data-id="591"]').click()
    page.click('#start')
    page.click('.option')
    assert page.locator('.feedback').is_visible()
    page.click('#reset')
    page.click('#next')
    assert page.locator('.card').first.get_attribute('data-id') == '13'
    page.click('#prev')
    page.click('#mix')
    assert page.locator('progress').get_attribute('max') == '5'
    page.click('#reset')
    page.fill('#query', '<img src=x onerror=alert(1)>')
    page.select_option('#level','BEPC')
    assert page.locator('img').count() == 0
    page.click('#reset')
    result = page.evaluate("""() => {
      let qcm=0,gap=0;
      for(const d of docs){
        read(d);
        if(document.querySelector('h1').textContent!==d.title)throw Error(d.n);
        el('start').click();
        for(const q of questions(d)){
          if(q.type==='choice'){
            document.querySelectorAll('.option')[q.answer].click();qcm++;
          } else {
            el('reveal').click();el('yes').click();gap++;
          }
          if(!document.querySelector('.feedback').textContent.includes(q.feedback))throw Error(d.n);
          el('continue').click();
        }
        const count=questions(d).length;
        if(document.querySelector('h1').textContent!==count+' / '+count)throw Error(d.n);
      }
      return [done.size,qcm,gap];
    }""")
    assert result == [599, 670, 431], result
    page.click('#reset')
    assert page.evaluate('done.size') == 0
    for width in [320, 390, 768, 1440]:
        page.set_viewport_size({"width": width, "height": 800})
        assert page.evaluate('document.documentElement.scrollWidth<=innerWidth'), width
    assert requests == [uri], requests
    assert not errors, errors[:2]
    print('Cours, QCM, réponses courtes', result, 'Aucune requête externe.')
    browser.close()
