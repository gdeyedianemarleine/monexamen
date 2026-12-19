#!/usr/bin/env bash
# Run from a macOS host with Xcode, an iPhone simulator and CocoaPods.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $(uname -s) != Darwin ]]; then
  echo "La compilation iOS nécessite macOS et Xcode." >&2
  exit 2
fi
xcodebuild -version
pod --version
flutter --version
flutter pub get --enforce-lockfile
python3 ios/verify_ios.py
flutter analyze --no-pub
flutter test --no-pub

api="${MISSION_API:-}"
live=false
if [[ -n "$api" ]]; then
  [[ "$api" =~ ^https://[A-Za-z0-9.-]+/api/lessons$ ]] || exit 2
  live=true
fi
if [[ -n "$api" && "$api" != https://* ]]; then
  echo "MISSION_API doit utiliser HTTPS." >&2
  exit 2
fi
flutter build ios --simulator --debug --no-pub --dart-define="MISSION_API=$api" --dart-define="MISSION_LIVE=$live"
sim_app=build/ios/iphonesimulator/Runner.app
python3 ios/verify_ios.py --simulator "$sim_app"

# Select an installed iOS simulator by UDID, without assuming a device generation.
device=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" in runtime:
        for device in devices:
            if device["name"].startswith("iPhone"):
                print(device["udid"])
                sys.exit(0)
sys.exit("Aucun simulateur iPhone disponible")
')
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -configuration Debug -destination "platform=iOS Simulator,id=$device" \
  -only-testing:RunnerTests/RunnerTests/testBundledCurriculum \
  -parallel-testing-enabled NO

# The pinned Flutter tool stops at the Xcode archive when signing is disabled.
flutter build ipa --release --no-codesign --no-pub --dart-define="MISSION_API=$api" --dart-define="MISSION_LIVE=$live"
archive=build/ios/archive/Runner.xcarchive
python3 ios/verify_ios.py --simulator "$sim_app" --archive "$archive"
ditto -c -k --keepParent "$sim_app" build/ios/mission-simulateur.zip
ditto -c -k --keepParent "$archive" build/ios/mission-archive-non-signee.zip
