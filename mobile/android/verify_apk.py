"""Contrôle de l’APK après apksigner verify et zipalign."""

import argparse
import hashlib
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT = ROOT / "build/app/outputs/flutter-apk/app-release.apk"


def verify(apk):
    with ZipFile(apk) as package:
        damaged = package.testzip()
        if damaged is not None:
            raise ValueError(f"Entrée ZIP endommagée, {damaged}")
        if len(set(package.namelist())) != len(package.namelist()):
            raise ValueError("Entrée ZIP en double")
        for path in package.namelist():
            if path.lower().endswith((".keystore", ".jks", "key.properties", ".p12", ".pfx", ".pem", ".key")):
                raise ValueError(f"Fichier interdit dans le paquet, {path}")
        for abi in ("arm64-v8a", "armeabi-v7a", "x86_64"):
            for name in ("libapp.so", "libflutter.so"):
                member = f"lib/{abi}/{name}"
                with package.open(member) as library:
                    if library.read(4) != b"\x7fELF":
                        raise ValueError(f"Bibliothèque invalide, {member}")
        for path in (ROOT / "assets").rglob("*"):
            if path.is_file():
                member = "assets/flutter_assets/" + path.relative_to(ROOT).as_posix()
                if package.read(member) != path.read_bytes():
                    raise ValueError(f"Ressource obsolète, {member}")
    print("Bibliothèques natives et ressources embarquées vérifiées.")
    checksum = hashlib.sha256()
    with apk.open("rb") as src:
        for chunk in iter(lambda: src.read(1024 * 1024), b""):
            checksum.update(chunk)
    print(checksum.hexdigest(), apk.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path, nargs="?", default=DEFAULT)
    verify(parser.parse_args().apk)
