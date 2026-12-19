"""Run the lab in Chromium without an API server or credentials."""

from pathlib import Path
import shutil

from playwright.sync_api import sync_playwright

WEB = Path(__file__).parent / "web"


def test_labs():
    with sync_playwright() as driver:
        browser = driver.chromium.launch(executable_path=shutil.which("chromium"))
        page = browser.new_page(
            viewport={"width": 320, "height": 720}, reduced_motion="reduce"
        )
        errors = []
        page.on("pageerror", lambda exc: errors.append(str(exc)))
        page.set_content('<div class="slide"><div id="lab"></div></div>')
        for css in ["style.css", "lab.css"]:
            page.add_style_tag(path=WEB / css)
        page.add_script_tag(
            type="module",
            content=(WEB / "lab.js").read_text()
            + "\nwindow.mount=mountLab;window.sample=sampleLab;",
        )
        page.wait_for_function("typeof window.mount === 'function'")
        assert page.evaluate("""() => {
            if (sample('lens',20,20,.5).diameter !== 0 ||
                sample('lens',20,30,.5).diameter !== 5 ||
                sample('lens',20,20,.5).power !== 5) return false;
            if(sample('foodweb',0,1,1).counts[30]<=sample('foodweb',3,1,1).counts[30])return false;
            if (sample('ohm',6,20,0).current !== .3) return false;
            if (sample('derivative',4,0,1).slope !== 8) return false;
            for(let angle=15;angle<=75;angle+=5){
                const ref=sample('projectile',24,90-angle,0);
                for(let i=0;i<=40;i++){
                    const p=sample('projectile',24,angle,i/40);
                    if(Math.abs(p.range-ref.range)>1e-10 ||
                       Math.abs(p.kinetic+p.potential-288)>1e-10) return false;
                }
            }
            return true;
        }""")
        for model, correct in [
            ("ohm", "0,30 A"),
            ("lens", "+5 δ"),
            ("foodweb", "La chenille"),
            ("projectile", "45°"),
            ("derivative", "8"),
        ]:
            page.evaluate("kind=>{mount(document.querySelector('#lab'),kind)}", model)
            assert page.evaluate("document.documentElement.scrollWidth<=innerWidth")
            cursor = page.get_by_role("slider").last
            assert cursor.input_value() == "0"
            page.get_by_text("Animer", exact=True).click()
            page.wait_for_function(
                "document.querySelector('input[max=\"1000\"]').valueAsNumber>0"
            )
            page.get_by_text("Pause", exact=True).click()
            cursor.fill("500")
            assert cursor.input_value() == "500"
            page.get_by_text("Teste ta compréhension", exact=True).click()
            page.get_by_role("button", name=correct, exact=True).click()
            assert "Exact !" in page.get_by_role("status").inner_text()
            page.get_by_text("Réinitialiser", exact=True).click()
            assert cursor.input_value() == "0"
            if model == "ohm":
                page.get_by_role("slider").first.fill("0")
                assert page.get_by_text("Animer", exact=True).is_disabled()
        assert not errors, errors
        browser.close()


if __name__ == "__main__":
    test_labs()
    print("5 simulations validées sous Chromium")
