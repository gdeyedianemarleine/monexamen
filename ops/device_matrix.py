"""Recette physique Flutter locale, sur les téléphones explicitement désignés."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

MOBILE = Path(__file__).resolve().parents[1] / "mobile"
sys.path[:0] = [str(MOBILE / "qa"), str(MOBILE / "ios")]
from run import classify, select, stage
from signing import configure, credentials, require


def command(*args, cwd=MOBILE, seconds=90):
    result = subprocess.run(args, cwd=cwd, timeout=seconds, capture_output=True, text=True)
    require(result.returncode == 0, f"Échec de {args[0]} {args[1]}.")
    return result.stdout


def validate_events(output):
    started = []
    completed = []
    finished = False
    for line in output.splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if not isinstance(event, dict):
            continue
        kind = event.get("type")
        if kind == "testStart" and event["test"]["name"].endswith("mission_lab_qa"):
            started.append(event["test"]["id"])
        if kind == "testDone" and event["testID"] in started:
            require(event.get("result") == "success" and not event.get("skipped"),
                    "Scénario ignoré ou en échec.")
            completed.append(event["testID"])
        if kind == "done":
            finished = event.get("success") is True
    require(len(started) == 1 and started == completed and finished, "Résultat Flutter incomplet.")


def devices():
    return json.loads(command("flutter", "devices", "--machine"))


def run_on(platform, serial):
    require(serial and not serial.startswith("-") and select(devices(), serial) == platform,
            "Appareil physique désigné indisponible.")
    if platform == "android":
        require(command("adb", "-s", serial, "get-state").strip() == "device",
                "Appareil Android non autorisé.")
        for prop in ["ro.kernel.qemu", "ro.boot.qemu"]:
            require(command("adb", "-s", serial, "shell", "getprop", prop).strip() in ("", "0"),
                    "Émulateur détecté.")
    else:
        require(sys.platform == "darwin", "iPhone physique requis sur macOS.")
        identity = credentials(serial)
    with tempfile.TemporaryDirectory(prefix="mission-qa-") as tmp:
        root = Path(tmp)
        stage(root, platform)
        if platform == "ios":
            configure(root, identity, qa=True)
        command("flutter", "pub", "get", "--offline", cwd=root, seconds=180)
        result = command("flutter", "test", "--machine", "--no-pub", "-d", serial,
                         f"--dart-define=QA_TARGET={platform}", "integration_test/lab_test.dart",
                         cwd=root, seconds=1200)
        validate_events(result)
    require(select(devices(), serial) == platform, "Appareil déconnecté en fin d’essai.")


def source_digest():
    h = hashlib.sha256()
    for name in ("lib", "assets", "pubspec.yaml", "pubspec.lock", "qa/journey.dart", "qa/device.dart.in"):
        path = MOBILE / name
        for file in sorted(path.rglob("*")) if path.is_dir() else [path]:
            if file.is_file():
                h.update(file.relative_to(MOBILE).as_posix().encode())
                h.update(hashlib.sha256(file.read_bytes()).digest())
    return h.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["inventory", "android", "ios", "both"])
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    os.environ["FLUTTER_SUPPRESS_ANALYTICS"] = "true"
    if args.target == "inventory":
        found = [classify(d) for d in devices()]
        print(json.dumps({osname: found.count(osname) for osname in ("android", "ios")}))
        return
    require(args.report is not None and not args.report.exists(), "Nouveau chemin --report requis.")
    targets = ["android", "ios"] if args.target == "both" else [args.target]
    report = dict(time=datetime.now(timezone.utc).isoformat(), test="mission_lab_qa",
                  build="integration_test", source_sha256=source_digest(), results={})
    for platform in targets:
        try:
            run_on(platform, os.getenv("MISSION_" + platform.upper() + "_DEVICE"))
            require(report["source_sha256"] == source_digest(), "Sources modifiées pendant la recette.")
        except (OSError, subprocess.TimeoutExpired, ValueError, KeyError, TypeError) as exc:
            reason = str(exc) if type(exc) is ValueError else "Outils ou résultat indisponibles."
            print(platform, reason, file=sys.stderr)
            report["results"][platform] = "not_validated"
        else:
            report["results"][platform] = "passed"
    with args.report.open("x") as stream:
        json.dump(report, stream, indent=2)
    require(all(value == "passed" for value in report["results"].values()),
            "Recette incomplète. Consulter le rapport.")
    print("Recette instrumentée réussie.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.TimeoutExpired, ValueError) as exc:
        raise SystemExit(str(exc) if type(exc) is ValueError else "Environnement de recette indisponible.")
