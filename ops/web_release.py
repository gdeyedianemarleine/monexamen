"""Stage Flutter and the authenticated console only. Exclude all draft data."""
from pathlib import Path
import shutil
import json

root = Path(__file__).resolve().parents[1]
build = root / "mobile/build/live"
out = root / "public"
if not (build / "main.dart.js").is_file():
    raise SystemExit("Flutter Web absent.")
if out.exists():
    if not (out / ".mission-build").is_file() or out.is_symlink():
        raise SystemExit("Le dossier public existe déjà et ne vient pas de cette compilation.")
    shutil.rmtree(out)
out.mkdir()
(out / ".mission-build").touch()
shutil.copytree(build, out / "app", ignore=shutil.ignore_patterns(
    "bank", "livres", "lessons.json", "offline.json", "scans_catalog.json", "annales_g.json", "curriculum.json", "epreuves.json", "bac-*.png", "*.map"))
for name in ("console.html", "console.js", "console.css", "support.js"):
    shutil.copyfile(root / "web" / name, out / name)
assert {p.name for p in (out / "app/assets/assets").rglob("*.json")} == {"documents.json", "workshops.json"}

# Public bibliographical records only. No internal solutions or manuscripts.
papers = json.loads((root / 'mobile/assets/epreuves.json').read_text())
for paper in papers:
    paper.pop('proposal', None)
(out / 'references.json').write_text(json.dumps(papers, ensure_ascii=False))

for film in ("tir","tangente","proportion"):
    (out / "media").mkdir(exist_ok=True)
    shutil.copyfile(root / "web/media" / (film+".mp4"),out / "media" / (film+".mp4"))
