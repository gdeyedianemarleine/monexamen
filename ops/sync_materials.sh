#!/usr/bin/env bash
# Private workstation. Synchronize only the reviewed, pinned catalogue.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="${MISSION_LIBRARY:-$HOME/.mission-studio}"
mkdir -p "$root"
exec 9>"$root/sync.lock"
flock -n 9 || exit 0
python3 ops/import_documents.py "$root/files" "$root/documents" "$@"
python3 ops/index_studio.py "$root/files" "$root/documents" --database "$root/atelier.sqlite" --ocr
