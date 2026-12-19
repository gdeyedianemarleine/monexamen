#!/usr/bin/env bash
# Android SDK 36 and JDK 17+; provide the standard Android debug keystore.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
dest="$(realpath -m "${1:?Dossier de sortie requis}")"
sdk="${ANDROID_HOME:?SDK Android requis}"
tools="$sdk/build-tools/36.0.0"
platform="$sdk/platforms/android-36/android.jar"
keystore="${ANDROID_USER_HOME:-$HOME/.android}/debug.keystore"
mkdir -p "$dest"
build="$(mktemp -d "$dest/intermediaires.XXXXXX")"
cd "$build"
mkdir assets classes
python3 "$src/build.py" assets/index.html
cp assets/index.html "$dest/MISSION-Hors-ligne.html"
"$tools/aapt2" compile --dir "$src/res" -o res.zip
"$tools/aapt2" link -I "$platform" -A assets --manifest "$src/AndroidManifest.xml" -o unsigned.apk res.zip
javac --release 11 -cp "$platform" -d classes "$src/Reader.java"
"$tools/d8" --lib "$platform" --min-api 24 --output . classes/ci/missionbepcbac/offline/*.class
python3 -c 'import zipfile; zipfile.ZipFile("unsigned.apk","a").write("classes.dex")'
"$tools/zipalign" -f 4 unsigned.apk aligned.apk
apk="$dest/MISSION-Hors-ligne-test.apk"
"$tools/apksigner" sign --ks "$keystore" --ks-key-alias androiddebugkey --ks-pass pass:android --out "$apk" aligned.apk
"$tools/apksigner" verify "$apk"
"$tools/aapt2" dump permissions "$apk" > permissions.txt
cat permissions.txt
if grep -q 'uses-permission' permissions.txt; then exit 1; fi
unzip -p "$apk" assets/index.html | cmp - assets/index.html
