"""Check the iOS project on any host, and native bundles after an Xcode build."""

import argparse
import json
from pathlib import Path
from plistlib import loads
from struct import unpack
import xml.etree.ElementTree as ET

IOS = Path(__file__).resolve().parent
NAME = "MISSION BEPC & BAC"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_project():
    for suffix in ["storyboard", "xcscheme", "xcworkspacedata"]:
        for file in IOS.rglob("*." + suffix):
            if "Pods" not in file.parts and ".symlinks" not in file.parts:
                ET.parse(file)
    info = loads((IOS / "Runner/Info.plist").read_bytes())
    require(info["CFBundleDisplayName"] == NAME, "Nom de l’application incorrect")
    require(
        info["CFBundleIdentifier"] == "$(PRODUCT_BUNDLE_IDENTIFIER)", "Identifiant figé"
    )
    for key in ["UIMainStoryboardFile", "UILaunchStoryboardName"]:
        ET.parse(IOS / "Runner/Base.lproj" / (info[key] + ".storyboard"))
    scheme = ET.parse(IOS / "Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme")
    require(
        scheme.find(".//TestableReference[@skipped='NO']") is not None,
        "XCTest désactivé",
    )
    project = (IOS / "Runner.xcodeproj/project.pbxproj").read_text()
    for ref in scheme.findall(".//BuildableReference"):
        require(ref.attrib["BlueprintIdentifier"] in project, "Cible Xcode inconnue")
    for file in ["RunnerTests.swift", "AppDelegate.swift", "Assets.xcassets"]:
        require(file in project, "Référence absente de Xcode " + file)
    for mode in ["Debug", "Release"]:
        xcconfig = (IOS / "Flutter" / (mode + ".xcconfig")).read_text()
        require(
            "Generated.xcconfig" in xcconfig and "Pods-Runner." in xcconfig,
            "Configuration Flutter/CocoaPods incomplète",
        )
    icons = IOS / "Runner/Assets.xcassets/AppIcon.appiconset"
    images = json.loads((icons / "Contents.json").read_text())["images"]
    require(
        any(image["idiom"] == "ios-marketing" for image in images),
        "Icône App Store absente",
    )
    for image in images:
        data = (icons / image["filename"]).read_bytes()
        scale = int(image["scale"][:-1])
        size = tuple(round(float(side) * scale) for side in image["size"].split("x"))
        require(
            data.startswith(b"\x89PNG\r\n\x1a\n")
            and unpack(">II", data[16:24]) == size,
            "Icône incorrecte " + image["filename"],
        )
    print("Projet Xcode, storyboards, ressources et cible de test vérifiés.")


def inspect_app(folder, platform):
    info = loads((folder / "Info.plist").read_bytes())
    require(info["CFBundleDisplayName"] == NAME, "Nom de l’application incorrect")
    require(info["DTPlatformName"] == platform, "Cible iOS incorrecte")
    binary = (folder / info["CFBundleExecutable"]).read_bytes()
    require(
        binary[:4]
        in (
            bytes.fromhex("cffaedfe"),
            bytes.fromhex("cafebabe"),
            bytes.fromhex("cafebabf"),
        ),
        "Exécutable Mach-O manquant",
    )
    bundled = folder / "Frameworks/App.framework/flutter_assets/assets/lessons.json"
    require(
        bundled.read_bytes() == (IOS.parent / "assets/lessons.json").read_bytes(),
        "Le cours embarqué diffère de la source",
    )
    print(f"Exécutable et contenus de {folder} vérifiés pour {platform}.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--simulator", type=Path)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    inspect_project()
    if args.simulator:
        inspect_app(args.simulator, "iphonesimulator")
    if args.archive:
        archive = loads((args.archive / "Info.plist").read_bytes())
        target = archive["ApplicationProperties"]["ApplicationPath"]
        require(target == "Applications/Runner.app", "Archive Xcode incorrecte")
        inspect_app(args.archive / "Products" / target, "iphoneos")
