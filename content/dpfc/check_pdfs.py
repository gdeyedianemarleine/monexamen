"""Vérifie localement les PDF de la DPFC déjà acquis pour la lecture."""

import hashlib
import json
from pathlib import Path
import sys


def verify(folder):
    sources = json.loads(
        Path(__file__).with_name("sources.json").read_text(encoding="utf-8")
    )
    for item in sources:
        file = folder / (item["id"][1:] + ".pdf")
        contents = file.read_bytes()
        if (
            not contents.startswith(b"%PDF-")
            or hashlib.sha256(contents).hexdigest() != item["sha256"]
        ):
            raise ValueError(
                f"Le fichier {file} a changé, contrôler la source et les pages."
            )
    print(len(sources), "empreintes PDF vérifiées")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
