"""Typeset the reviewed Markdown solutions. Only local diagrams may be embedded."""
import argparse
from pathlib import Path
import shutil
import subprocess
import base64
from playwright.sync_api import sync_playwright
from register_g import ROOT, SOLUTIONS

STYLE = """<meta charset="utf-8"><style>
@page {size:A4;margin:19mm 17mm 21mm}
body{font:10.5pt/1.48 'DejaVu Sans';color:#1b2b4c;margin:0}
h1,h2,h3,h4{break-after:avoid;line-height:1.25}h1{font-size:19pt;color:#3532a8;border-bottom:3px solid #1658b0;padding-bottom:12px}
h2{font-size:14pt;color:#164c89}h3{font-size:11pt;color:#007162}
a{color:inherit;text-decoration:none}table{border-collapse:collapse;font-size:9pt;width:100%}
th{background:#e2ebf9}tr,img,pre,figure{break-inside:avoid}td,th{border:1px solid #afc3dd;padding:5px}
img{max-width:100%;max-height:209mm}figure{margin:10pt auto;text-align:center}figcaption{font-size:9pt}
pre{font:8pt/1.3 'DejaVu Sans Mono';white-space:pre-wrap;background:#f1f4fc;padding:7px}
p,li{orphans:2;widows:2}strong{color:#1d3170}p{margin:8pt 0}math{font-size:100%}
</style>"""


def publish(output):
    output.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which('chromium'))
        page = browser.new_page(java_script_enabled=False)
        page.route("**/*", lambda route: route.abort())
        for name in SOLUTIONS.values():
            path = ROOT / "content" / ("corrige_" + name + ".md")
            body = path.read_text()
            diagram = path.with_suffix(".svg")
            if diagram.is_file() and diagram.name not in body:
                body += f"\n\n![Annexe graphique]({diagram.name})\n"
            html = subprocess.run(["pandoc","--mathml","-f","markdown-raw_html","-t","html"],
                                  input=body,text=True,check=True,capture_output=True).stdout
            if diagram.is_file():
                data = base64.b64encode(diagram.read_bytes()).decode()
                html = html.replace('src="'+diagram.name+'"','src="data:image/svg+xml;base64,'+data+'"')
            page.set_content(STYLE+html)
            if not page.evaluate("Array.from(document.images).every(x=>x.naturalWidth>0)"):
                raise ValueError(name)
            page.pdf(path=output/(path.stem+".pdf"), prefer_css_page_size=True, print_background=True,
                     display_header_footer=True,header_template='<span></span>',
                     footer_template='<div style="width:100%;font-size:9px;text-align:center;color:#364670">MISSION BEPC &amp; BAC    /    Corrigé pédagogique non officiel    •    <span class="pageNumber"></span> / <span class="totalPages"></span></div>')
        browser.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    publish(parser.parse_args().output)
