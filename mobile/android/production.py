"""Compilation de distribution Android, sans publication automatique."""

import argparse
import hashlib
import http.client
import ipaddress
import json
import os
from pathlib import Path
import re
import socket
import subprocess
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]


def required(name):
    value = os.getenv(name)
    if not value or not value.strip():
        raise ValueError(f"Variable manquante : {name}")
    return value


def validate_url(api):
    if not re.fullmatch(r"https://[A-Za-z0-9.-]+(?::[0-9]{1,5})?/api/lessons", api):
        raise ValueError("URL requise en HTTPS, sans identifiants, terminée par /api/lessons")
    url = urlsplit(api)
    host = url.hostname or ""
    labels = host.split(".")
    if (
        len(labels) < 2
        or not all(re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", x) for x in labels)
        or not labels[-1].isalpha()
        or labels[-1] in ("localhost", "local", "example", "invalid", "test", "internal")
        or ".".join(labels[-2:]) in ("example.com", "example.net", "example.org")
        or url.port == 0
    ):
        raise ValueError("Nom de domaine public et port valides requis")
    return host, url.port or 443


def probe(api):
    host, port = validate_url(api)
    addresses = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    if not addresses or any(not ipaddress.ip_address(a[4][0]).is_global for a in addresses):
        raise ValueError("Le domaine doit pointer vers une adresse publique")
    # Aucun secret, cookie ou en-tête de connexion. Aucun suivi de redirection.
    conn = http.client.HTTPSConnection(host, port, timeout=15)
    try:
        conn.request("GET", "/api/lessons", headers={"Accept": "application/json"})
        response = conn.getresponse()
        if response.status != 200 or response.headers.get_content_type() != "application/json":
            raise ValueError("L’API doit répondre en JSON avec le statut 200")
        data = json.loads(response.read(32 * 1024 * 1024))
        if not isinstance(data, dict) or data.get("role") is not None or not isinstance(data.get("lessons"), list):
            raise ValueError("Réponse du catalogue public invalide")
    finally:
        conn.close()


def settings():
    api = required("MISSION_API")
    validate_url(api)
    path = Path(required("MISSION_KEYSTORE"))
    if not path.is_absolute() or not path.is_file() or path.resolve().is_relative_to(ROOT.parent):
        raise ValueError("Utiliser un fichier de clés absolu hors du dépôt")
    for name in ["MISSION_STORE_PASSWORD", "MISSION_KEY_ALIAS", "MISSION_KEY_PASSWORD"]:
        required(name)
    digest = required("MISSION_CERT_SHA256").replace(":", "").lower()
    if not re.fullmatch("[0-9a-f]{64}", digest):
        raise ValueError("Empreinte SHA-256 du certificat invalide")
    return api, digest


def run(*args, **kwargs):
    return subprocess.run(args, cwd=ROOT, check=True, **kwargs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=("check", "apk", "appbundle"))
    target = parser.parse_args().target
    api, digest = settings()
    if target == "check":
        probe(api)
        print("Paramètres présents et catalogue HTTPS accessible.")
        return
    outputs = ROOT / "build/app/outputs"
    apk = target == "apk"
    if apk:
        tools = Path(required("ANDROID_HOME")) / "build-tools/36.0.0"
    # Gradle lance la sonde check avant d’autoriser la signature.
    run("flutter", "build", target, "--release", "--no-pub",
        "--dart-define=MISSION_LIVE=true", f"--dart-define=MISSION_API={api}",
        env=dict(os.environ, MISSION_ANDROID_MODE="production"))
    if apk:
        artifact = outputs / "flutter-apk/app-release.apk"
        certs = run(tools / "apksigner", "verify", "--print-certs", artifact,
                    stdout=subprocess.PIPE, text=True).stdout
        if re.findall(r"certificate SHA-256 digest: ([0-9a-fA-F]+)", certs.lower(), re.I) != [digest]:
            raise ValueError("Empreinte de l’APK inattendue")
        run(tools / "zipalign", "-c", "-P", "16", "4", artifact)
        run("python3", "android/verify_apk.py", artifact)
    else:
        artifact = outputs / "bundle/release/app-release.aab"
        run("jarsigner", "-verify", artifact)
        certs = run("keytool", "-printcert", "-jarfile", artifact,
                    stdout=subprocess.PIPE, text=True).stdout
        if digest not in certs.lower().replace(":", ""):
            raise ValueError("Empreinte du bundle inattendue")
    sha = hashlib.sha256(artifact.read_bytes()).hexdigest()
    artifact.with_suffix(artifact.suffix + ".sha256").write_text(f"{sha}  {artifact.name}\n")
    print(f"Artefact vérifié : {artifact}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, http.client.HTTPException, subprocess.CalledProcessError) as exc:
        raise SystemExit(f"Production interrompue. {exc}") from None
