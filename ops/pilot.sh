#!/usr/bin/env bash
# Build the anonymous reader in a separate directory. No editorial samples.
set -euo pipefail
cd "$(dirname "$0")/../mobile"
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run \
  --base-href /app/ --pwa-strategy=none --dart-define=MISSION_PILOT=true --output=build/pilot
python3 - <<'PY'
from pathlib import Path
target = Path('build/pilot/assets/assets')
for name in ('lessons.json','curriculum.json','epreuves.json'):
    (target / name).unlink(missing_ok=True)
for figure in (target / 'figures').glob('bac-*.png'):
    figure.unlink()
assert not list(Path('build/pilot').rglob('lessons.json'))
PY
