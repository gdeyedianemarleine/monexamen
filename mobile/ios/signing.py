"""Vérifier une identité Apple et un profil existants, sans provisionnement."""

from datetime import datetime, timezone
import hashlib
import os
from pathlib import Path
import plistlib
import re
import subprocess

BASE = "ci.missionbepcbac.missionReader"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def execute(*cmd, cwd=None):
    # Les journaux de signature peuvent contenir l’identité ou l’UDID du téléphone.
    result = subprocess.run(cmd, cwd=cwd, capture_output=True)
    require(result.returncode == 0, f"Échec de {cmd[0]} {cmd[1]} (code {result.returncode}).")
    return result.stdout


def validate(profile, team, bundle, digest, device=None):
    require(re.fullmatch("[A-Z0-9]{10}", team), "Équipe Apple invalide.")
    require(re.fullmatch(r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle), "Identifiant iOS invalide.")
    require(re.fullmatch(r"[0-9A-Fa-f-]{36}", profile["UUID"]), "UUID du profil invalide.")
    require(team in profile["TeamIdentifier"] and "iOS" in profile["Platform"], "Profil iOS incompatible.")
    expires = profile["ExpirationDate"].replace(tzinfo=timezone.utc)
    require(expires > datetime.now(timezone.utc), "Profil expiré.")
    ent = profile["Entitlements"]
    require(ent.get("com.apple.developer.team-identifier") == team, "Équipe non autorisée.")
    require(ent.get("application-identifier") in {
        prefix + "." + bundle for prefix in profile["ApplicationIdentifierPrefix"]
    }, "L’identifiant du profil ne correspond pas à l’application.")
    require(not profile.get("ProvisionsAllDevices"), "Profil entreprise refusé.")
    if device:
        require(ent.get("get-task-allow") is True and device in profile.get("ProvisionedDevices", []),
                "Téléphone absent du profil de développement.")
    else:
        require(ent.get("get-task-allow") is False and "ProvisionedDevices" not in profile,
                "Profil App Store requis.")
    certs = [der for der in profile["DeveloperCertificates"]
             if hashlib.sha256(der).hexdigest() == digest]
    require(len(certs) == 1, "Certificat attendu absent du profil.")
    # Identifiant de clé utilisé par security find-identity et Xcode.
    return hashlib.sha1(certs[0]).hexdigest().upper()


def credentials(device=None):
    prefix = "MISSION_IOS_QA_" if device else "MISSION_IOS_"
    def get(name):
        value = os.getenv(prefix + name)
        require(value, f"Variable requise : {prefix + name}")
        return value
    team = get("TEAM")
    bundle = get("BUNDLE_ID")
    if device:
        require(bundle.endswith(".qa"), "Identifiant de test .qa obligatoire.")
    else:
        require(not bundle.endswith(".qa"), "Identifiant de recette refusé.")
    digest = get("CERT_SHA256").replace(":", "").lower()
    path = Path(get("PROFILE"))
    require(path.is_absolute() and path.is_file() and
            not path.resolve().is_relative_to(Path(__file__).resolve().parents[2]),
            "Choisir un profil existant situé hors du dépôt.")
    profile = plistlib.loads(execute("security", "cms", "-D", "-i", path))
    identity = validate(profile, team, bundle, digest, device)
    kind = "Apple Development" if device else "Apple Distribution"
    lines = execute("security", "find-identity", "-v", "-p", "codesigning").decode().splitlines()
    require(any(identity in line and f'"{kind}:' in line for line in lines),
            "Identité Apple valide indisponible dans le trousseau.")
    return team, bundle, profile["UUID"], identity, digest


def configure(root, settings, qa=False):
    team, bundle, uuid, identity, _ = settings
    project = root / "ios/Runner.xcodeproj/project.pbxproj"
    text = project.read_text()
    source = BASE + (".qa" if qa else "")
    key = f"PRODUCT_BUNDLE_IDENTIFIER = {source};"
    require(text.count(key) == 3, "Cible Runner incompatible.")
    # Cible Runner uniquement, sans modifier les cibles CocoaPods.
    project.write_text(text.replace(key, "\n".join([
        f"PRODUCT_BUNDLE_IDENTIFIER = {bundle};",
        "CODE_SIGN_STYLE = Manual;",
        f"DEVELOPMENT_TEAM = {team};",
        f'PROVISIONING_PROFILE_SPECIFIER = "{uuid}";',
        f'"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "{identity}";',
    ])))
