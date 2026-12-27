#!/bin/bash
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then
    echo "The menu app requires macOS. Run bash Scripts/test.sh to try mesa-plan." >&2
    exit 1
fi
source "$(dirname "$0")/compiler.sh"
# File providers can add Finder metadata while the app is being signed.
# Assemble a fresh bundle in the system temp directory, then copy the verified output.
stage="$(mktemp -d "${TMPDIR:-/tmp}/mesa-ia.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
app="$stage/Mesa IA.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$stage/Mesa.iconset"
plutil -lint Resources/Info.plist Resources/*.lproj/InfoPlist.strings
cp -X Resources/Info.plist "$contents/Info.plist"
cp -RX Resources/*.lproj "$contents/Resources/"
cp -X LICENSE "$contents/Resources/LICENSE.txt"
swiftc "${linked[@]}" -parse-as-library Sources/MesaIA/*.swift -o "$contents/MacOS/MesaIA"
swiftc "${flags[@]}" Scripts/Icon.swift -o "$out/icon"
"$out/icon" "$stage/Mesa.iconset"
iconutil -c icns "$stage/Mesa.iconset" -o "$contents/Resources/Mesa.icns"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --norsrc --keepParent "$app" "$out/Mesa-IA-$(uname -m).zip"
ditto --noextattr "$app" "$out/Mesa IA.app"
codesign --verify --verbose=2 "$out/Mesa IA.app"
printf 'Menu app   %s\nPlanner    %s\nArchive    %s\n' \
    "$out/Mesa IA.app" "$out/mesa-plan" "$out/Mesa-IA-$(uname -m).zip"
