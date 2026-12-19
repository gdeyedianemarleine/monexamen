"""Exécute une recette Flutter dans une copie temporaire, sans service distant."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def classify(device):
    platform = device.get("targetPlatform", "")
    if not device.get("isSupported") or device.get("emulator") is not False:
        return None
    if platform.startswith("android-"):
        return "android"
    if platform == "ios":
        return "ios"
    return None


def select(devices, serial):
    matching = [d for d in devices if d.get("id") == serial]
    if len(matching) != 1 or not classify(matching[0]):
        raise ValueError("Appareil mobile physique compatible introuvable.")
    return classify(matching[0])


def stage(dest, platform):
    for name in ("assets", "lib", platform):
        shutil.copytree(
            ROOT / name,
            dest / name,
            ignore=shutil.ignore_patterns(
                ".gradle",
                ".cxx",
                "build",
                "ephemeral",
                ".symlinks",
                "Pods",
                "local.properties",
                "Generated.xcconfig",
                "flutter_export_environment.sh",
                "key.properties",
                "*.keystore",
                "*.jks",
                "xcuserdata",
                "*.p12",
                "GeneratedPluginRegistrant.*",
                "*.mobileprovision",
            ),
        )
    shutil.copy(ROOT / "pubspec.lock", dest)
    pub = (ROOT / "pubspec.yaml").read_text()
    if "\n  integration_test:" not in pub:
        pub = pub.replace(
            "dev_dependencies:\n",
            "dev_dependencies:\n  integration_test:\n    sdk: flutter\n",
            1,
        )
    (dest / "pubspec.yaml").write_text(pub)
    if platform == "android":
        file = dest / "android/app/build.gradle.kts"
        package = "ci.missionbepcbac.mission_reader"
        before = f'applicationId = "{package}"'
        after = f'applicationId = "{package}.qa"'
    else:
        file = dest / "ios/Runner.xcodeproj/project.pbxproj"
        before = "PRODUCT_BUNDLE_IDENTIFIER = ci.missionbepcbac.missionReader"
        after = before + ".qa"
    source = file.read_text()
    if before not in source:
        raise ValueError("Identifiant de test non configuré.")
    file.write_text(source.replace(before, after))
    folder = dest / "integration_test"
    folder.mkdir()
    shutil.copy(HERE / "journey.dart", folder)
    shutil.copy(HERE / "device.dart.in", folder / "lab_test.dart")


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--list", action="store_true")
    group.add_argument("--device", help="Identifiant Flutter exact du téléphone dédié")
    group.add_argument(
        "--check", choices=["android", "ios"], help="Analyse statique sans téléphone"
    )
    args = parser.parse_args()
    os.environ["FLUTTER_SUPPRESS_ANALYTICS"] = "true"
    platform = args.check
    if not platform:
        devices = json.loads(
            subprocess.check_output(["flutter", "devices", "--machine"])
        )
        if args.list:
            available = [d for d in devices if classify(d)]
            print(f"{len(available)} appareil(s) physique(s) compatible(s).")
            for d in available:
                print(classify(d), d["id"])
            return
        platform = select(devices, args.device)
    with tempfile.TemporaryDirectory(prefix="mission-qa-") as folder:
        dest = Path(folder)
        stage(dest, platform)
        subprocess.run(["flutter", "pub", "get", "--offline"], cwd=dest, check=True)
        if args.check:
            subprocess.run(
                ["dart", "analyze", "integration_test"], cwd=dest, check=True
            )
            print("Analyse de la recette réussie. Aucun appareil testé.")
            return
        command = [
            "flutter",
            "test",
            "--no-pub",
            "--machine",
            "-d",
            args.device,
            f"--dart-define=QA_TARGET={platform}",
            "integration_test/lab_test.dart",
        ]
        result = subprocess.run(command, cwd=dest, text=True, stdout=subprocess.PIPE)
        test_id = None
        passed = False
        for line in result.stdout.splitlines():
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if not isinstance(event, dict):
                continue
            if event.get("type") == "testStart" and event["test"]["name"].endswith(
                "mission_lab_qa"
            ):
                test_id = event["test"]["id"]
            if (
                event.get("type") == "testDone"
                and test_id is not None
                and event["testID"] == test_id
                and not event.get("skipped")
            ):
                passed = event["result"] == "success"
        if result.returncode or not passed:
            print(result.stdout[-3000:])
            raise SystemExit("Échec ou absence de résultat de mission_lab_qa.")
        print(f"Recette physique réussie sur {platform}. Cinq activités vérifiées.")


if __name__ == "__main__":
    try:
        run()
    except (ValueError, subprocess.CalledProcessError, FileNotFoundError) as exc:
        raise SystemExit(str(exc))
