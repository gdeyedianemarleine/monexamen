"""Create a new directory with only the production function and precompiled web."""
import json
from pathlib import Path
import shutil
import sys

base = Path(__file__).resolve().parents[1]
dest = Path(sys.argv[1]).resolve()
dest.mkdir(mode=0o700)
for name in [
    "content/dpfc/propositions.json", "content/release.json",
    ".python-version", "requirements.txt", "api/mission.py", "web/catalog.json",
    "accounts.py", "approvals.py", "server.py", "support_api.py", "billing.py",
    "lab_ai.py", "operations.py", "content/technical.json", "content/extension.json", "study_api.py", "community_api.py", "privacy.py", "progress.py", "pg_store.py", "live_catalog.py",
]:
    (dest / name).parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(base / name, dest / name)
shutil.copytree(base / "mobile/assets/figures",dest / "mobile/assets/figures")
config = json.loads((base / "vercel.json").read_text())
config["buildCommand"] = ""
(dest / "vercel.json").write_text(json.dumps(config, indent=2))
assert (base / "public/.mission-build").is_file()
shutil.copytree(base / "public", dest / "public", ignore=shutil.ignore_patterns(".mission-build"))

# Reuse the private worker's page exports without staging any original file.
if len(sys.argv) > 2:
    import re
    pages = Path(sys.argv[2]).resolve()
    index = json.loads((pages/'index.json').read_text())
    if index != json.loads((base/'mobile/assets/documents.json').read_text()):
        raise ValueError('Index des documents périmé')
    target = dest/'public/documents'
    target.mkdir()
    shutil.copyfile(pages/'index.json',target/'index.json')
    classes = json.loads((pages/'classes.json').read_text())
    if not isinstance(classes,list):
        raise ValueError('Liste de documents de classe attendue')
    for book in classes:
        if set(book) != {'id','pages','title','level','subject','series','kind'}:
            raise ValueError('Champs privés dans le catalogue')
    for item in [*index.values(), *classes]:
        key = item['id']
        if not re.fullmatch('[0-9a-f]{64}',key) or not 1<=item['pages']<=10000:
            raise ValueError('Document invalide')
        (target/key).mkdir(exist_ok=True)
        for n in range(1,item['pages']+1):
            filename=f'{n}.jpg'
            path=pages/key/filename
            if path.is_symlink() or path.resolve().parent.parent!=pages or path.stat().st_size>10000000:
                raise ValueError('Page incorrecte')
            with path.open('rb') as stream:
                if stream.read(3)!=b'\xff\xd8\xff':
                    raise ValueError('JPEG attendu')
            shutil.copyfile(path,target/key/filename)
    shutil.copyfile(pages/'classes.json',target/'classes.json')
