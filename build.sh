#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="${1:-build}/Keytar.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp Info.plist "$contents/"
cp LICENSE Keytar.icns "$contents/Resources/"
swiftc -module-cache-path "${SWIFT_MODULECACHE_PATH:-$PWD/build/cache}" -swift-version 6 -O -whole-module-optimization -target "$(uname -m)-apple-macosx14" Sources/*.swift -o "$contents/MacOS/Keytar"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
