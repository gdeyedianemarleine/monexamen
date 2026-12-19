"""Exporte les index éditoriaux pour les tableurs."""

import csv
import io
import json
from pathlib import Path

ROOT = Path(__file__).parent
NAMES = ("sources", "progression", "alignment")


def read(name):
    return json.loads((ROOT / f"{name}.json").read_text(encoding="utf-8"))


def spreadsheet(name):
    data = read(name)
    buffer = io.StringIO()
    writer = csv.DictWriter(buffer, fieldnames=data[0].keys())
    writer.writeheader()
    for item in data:
        writer.writerow(
            {k: " • ".join(v) if isinstance(v, list) else v for k, v in item.items()}
        )
    return buffer.getvalue().encode("utf-8-sig")


if __name__ == "__main__":
    for name in NAMES:
        (ROOT / f"{name}.csv").write_bytes(spreadsheet(name))
