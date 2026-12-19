#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v flutter >/dev/null; then
  sdk="$(mktemp -d)/flutter"
  git clone --depth 1 --branch 3.38.9 https://github.com/flutter/flutter.git "$sdk"
  export PATH="$sdk/bin:$PATH"
fi
(
  cd mobile
  flutter pub get --enforce-lockfile
  flutter build web --release --no-web-resources-cdn --no-wasm-dry-run --no-pub \
    --base-href /app/ --pwa-strategy=none --dart-define=MISSION_LIVE=true --output=build/live
)
python3 ops/web_release.py
