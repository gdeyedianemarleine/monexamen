"""Exporter localement une IPA App Store signée sur un Mac déjà provisionné."""

import argparse
import hashlib
from pathlib import Path
import plistlib
import shutil
import sys
import tempfile

from signing import configure, credentials, execute, require
from verify_ios import inspect_app, inspect_project

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "android"))
from production import probe, required


def export_options(settings):
    team, bundle, uuid, identity, _ = settings
    return dict(method="app-store-connect", destination="export",
                signingStyle="manual", signingCertificate=identity,
                teamID=team, provisioningProfiles={bundle: uuid},
                manageAppVersionAndBuildNumber=False, uploadSymbols=False)


def export(root, settings, api):
    for folder in ["lib", "assets", "ios"]:
        shutil.copytree(ROOT / folder, root / folder, ignore=shutil.ignore_patterns(
            "Pods", "ephemeral", "Generated.xcconfig", "flutter_export_environment.sh",
            ".symlinks", "xcuserdata", "GeneratedPluginRegistrant.*", "*.mobileprovision",
            "*.p12", "*.pem", "*.key", "__pycache__", "build"))
    for name in ["pubspec.yaml", "pubspec.lock"]:
        shutil.copyfile(ROOT / name, root / name)
    configure(root, settings)
    execute("flutter", "pub", "get", "--enforce-lockfile", cwd=root)
    execute("flutter", "build", "ios", "--release", "--no-pub", "--config-only",
            "--no-codesign", "--dart-define=MISSION_LIVE=true",
            f"--dart-define=MISSION_API={api}", cwd=root)
    execute("pod", "install", cwd=root / "ios")
    archive = root / "Runner.xcarchive"
    execute("xcodebuild", "archive", "-workspace", "ios/Runner.xcworkspace", "-scheme",
            "Runner", "-configuration", "Release", "-destination", "generic/platform=iOS",
            "-archivePath", archive, cwd=root)
    options = root / "ExportOptions.plist"
    options.write_bytes(plistlib.dumps(export_options(settings)))
    execute("xcodebuild", "-exportArchive", "-archivePath", archive, "-exportPath",
            root / "export", "-exportOptionsPlist", options, cwd=root)
    packages = list((root / "export").glob("*.ipa"))
    require(len(packages) == 1, "IPA absente ou ambiguë.")
    ipa = packages[0]
    execute("ditto", "-x", "-k", ipa, root / "inspection")
    app = root / "inspection/Payload/Runner.app"
    inspect_app(app, "iphoneos")
    info = plistlib.loads((app / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == settings[1], "Identifiant IPA inattendu.")
    execute("codesign", "--verify", "--deep", "--strict", app)
    execute("codesign", "--display", "--extract-certificates", app, cwd=root)
    require(hashlib.sha256((root / "codesign0").read_bytes()).hexdigest() == settings[4],
            "Certificat de signature IPA inattendu.")
    assets = app / "Frameworks/App.framework/flutter_assets/assets"
    for path in (ROOT / "assets").rglob("*"):
        if path.is_file() and not path.name.startswith("."):
            require((assets / path.relative_to(ROOT / "assets")).read_bytes() == path.read_bytes(),
                    "Ressource absente ou obsolète dans l’IPA.")
    return ipa


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["check", "export"])
    args = parser.parse_args()
    require(sys.platform == "darwin", "Signature impossible sans macOS et Xcode.")
    inspect_project()
    settings = credentials()
    api = required("MISSION_API")
    probe(api)
    if args.action == "check":
        print("Identité, profil et API vérifiés. Aucune signature effectuée.")
        return
    destination = ROOT / "build/ios/MISSION.ipa"
    digest = destination.with_suffix(".ipa.sha256")
    require(not destination.exists() and not digest.exists(), "Sortie déjà présente.")
    with tempfile.TemporaryDirectory() as tmp:
        ipa = export(Path(tmp), settings, api)
        destination.parent.mkdir(parents=True, exist_ok=True)
        with destination.open("xb") as out, ipa.open("rb") as src:
            shutil.copyfileobj(src, out)
        with digest.open("x") as out:
            out.write(f"{hashlib.sha256(destination.read_bytes()).hexdigest()}  {destination.name}\n")
    print("IPA signée et contrôlée. Aucun envoi à Apple.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, plistlib.InvalidFileException) as exc:
        raise SystemExit(str(exc) if isinstance(exc, ValueError) else
                         "Contrôle iOS impossible. Vérifier les outils, le profil et les fichiers.")
