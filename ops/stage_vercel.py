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
