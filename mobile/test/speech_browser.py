"""Browser API contract using synthetic SpeechRecognition events, no microphone."""
import shutil
import subprocess
import tempfile
from pathlib import Path

from playwright.sync_api import sync_playwright

MOBILE = Path(__file__).resolve().parents[1]
STUB = """
const engine = class {
  start() {
    window.recording = true;
    this.onstart({});
    const samples = [' tension ', 'et courant'];
    this.onresult({results: {length: samples.length, item(i) {
      return {item(j) {return {transcript:samples[i]};}};
    }}});
    if(window.deny) this.onerror({error:'not-allowed'});
    else this.onend({});
  }
  abort() {window.recording = false;}
}
window.SpeechRecognition = null;
window.webkitSpeechRecognition = null;
if(window.api) window[window.api] = engine;
"""


def main():
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as playwright:
        script = Path(tmp) / "speech.js"
        subprocess.run(
            ["dart", "compile", "js", "test/speech_browser.dart", "-o", str(script)],
            cwd=MOBILE, check=True,
        )

        browser = playwright.chromium.launch(executable_path=shutil.which("chromium"))
        for api in ["SpeechRecognition", "webkitSpeechRecognition", ""]:
            for denied in [False, True]:
                page = browser.new_page()
                logs = []
                errors = []
                page.on("console", lambda event: logs.append(event.text))
                page.on("pageerror", lambda event: errors.append(str(event)))
                page.route("**/*",lambda route:route.fulfill(content_type="text/html", body="<html></html>"))
                page.goto("http://127.0.0.1/")
                page.evaluate("([api,deny])=>Object.assign(window,{api,deny})", [api,denied])
                page.add_script_tag(content=STUB)
                page.add_script_tag(path=script)
                assert not errors, errors
                if not api:
                    assert logs == ["Unavailable"], logs
                else:
                    assert logs[:2] == ["Ready","Transcript tension et courant"], logs
                    assert ("refusé" in logs[-1] if denied else logs[-1]=="Ended"), logs
                    assert page.evaluate("window.recording") is False
                page.close()
        browser.close()
        print("SpeechRecognition • 6 browser contract checks passed")


if __name__ == "__main__":
    main()
