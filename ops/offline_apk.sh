#!/usr/bin/env bash
# Finish the offline build with the verified scans. Do not ship the intermediate APK.
set -euo pipefail
cd "$(dirname "$0")/.."
pages="${1:?Dossier des scans requis}"
dest="${2:?Dossier de sortie requis}"
tools="$ANDROID_HOME/build-tools/36.0.0"
key="${ANDROID_USER_HOME:-$HOME/.android}/debug.keystore"
mkdir -p "$dest"
case "${MISSION_OFFLINE_SIGNING:-test}" in
  distribution)
    key="${MISSION_KEYSTORE:?}"
    expected="${MISSION_CERT_SHA256:?}"
    expected="${expected//:/}"
    [[ "$expected" =~ ^[0-9a-fA-F]{64}$ ]]
    [[ "${MISSION_KEY_ALIAS:?}" != androiddebugkey ]]
    : "${MISSION_STORE_PASSWORD:?}" "${MISSION_KEY_PASSWORD:?}"
    sign=(--ks-key-alias "$MISSION_KEY_ALIAS" --ks-pass env:MISSION_STORE_PASSWORD --key-pass env:MISSION_KEY_PASSWORD)
    ;;
  test)
    sign=(--ks-key-alias androiddebugkey --ks-pass pass:android)
    # Some hosted runners isolate Gradle's signing store from the shell.
    # Create an ephemeral test certificate only for this standalone package.
    if [[ ! -f "$key" ]]; then
        key="$(mktemp -d "${RUNNER_TEMP:-$dest}/mission-sign.XXXXXX")/debug.keystore"
        keytool -genkeypair -keystore "$key" -storetype PKCS12 -storepass android \
            -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 3650 \
            -dname "CN=Android Debug,O=MISSION Test,C=CI" -noprompt
    fi
    ;;
  *) echo 'Mode de signature inconnu' >&2; exit 1 ;;
esac
base=mobile/build/app/outputs/flutter-apk/app-release.apk
"$tools/aapt2" dump permissions "$base" > "$dest/permissions.txt"
grep -q 'ci.missionbepcbac.compacte' "$dest/permissions.txt"
if grep -qE 'android.permission.(INTERNET|ACCESS_NETWORK_STATE)' "$dest/permissions.txt"; then
    echo 'Permission réseau interdite' >&2
    exit 1
fi
python3 mobile/android/verify_apk.py "$base"
cp "$base" "$dest/assemblage.apk"
python3 ops/offline_scans.py add "$pages" "$dest/assemblage.apk"
"$tools/zipalign" -f -P 16 4 "$dest/assemblage.apk" "$dest/aligne.apk"
"$tools/apksigner" sign --v4-signing-enabled false --ks "$key" "${sign[@]}" --out "$dest/candidate.apk" "$dest/aligne.apk"
"$tools/apksigner" verify --verbose --print-certs "$dest/candidate.apk" | tee "$dest/signature.txt"
if [[ "${MISSION_OFFLINE_SIGNING:-test}" == distribution ]]; then
    actual=$(awk '/^Signer #1 certificate SHA-256 digest:/ {print $NF}' "$dest/signature.txt")
    [[ "${actual,,}" == "${expected,,}" ]]
    if grep -qi 'Android Debug' "$dest/signature.txt"; then exit 1; fi
fi
apk="$dest/candidate.apk"
"$tools/zipalign" -c -P 16 4 "$apk"
python3 ops/offline_scans.py verify "$pages" "$apk"
python3 mobile/android/verify_apk.py "$apk"


size=$(stat -c%s "$apk")
echo "Taille finale : $size octets"
test "$size" -lt 300673957
mv "$apk" "$dest/MISSION-Integrale.apk"
(cd "$dest" && sha256sum MISSION-Integrale.apk > MISSION-Integrale.apk.sha256)
