#!/bin/bash
# Builds one Keytar.app for Intel (macOS 10.10 and newer) and Apple silicon (macOS 11 and newer).
set -eu
cd "$(dirname "$0")"
app="${1:-build}/Keytar.app"
contents="$app/Contents"
cache="${SWIFT_MODULECACHE_PATH:-$PWD/build/cache}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
rm -rf "$app"
mkdir -p "$contents/MacOS" "$contents/Resources" "$contents/Frameworks"
cp Info.plist "$contents/"
cp LICENSE Keytar.icns "$contents/Resources/"

compile() { # architecture, oldest macOS
    # The optional Swift compatibility archives have no Intel code in recent tools. Keytar needs none of them.
    swiftc -module-cache-path "$cache/$1" -swift-version 5 -O -whole-module-optimization \
        -runtime-compatibility-version none -target "$1-apple-macosx$2" \
        -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
        Sources/*.swift -o "$work/$1"
}
compile x86_64 10.10 & intel=$!
compile arm64 11.0 & silicon=$!
wait $intel
wait $silicon
lipo -create "$work/x86_64" "$work/arm64" -output "$contents/MacOS/Keytar"

# macOS before 10.14.4 has no built-in Swift. Bundle the libraries Keytar needs; newer systems use their own.
runtime="$(dirname "$(xcrun -f swiftc)")/../lib/swift-5.0/macosx"
bundle() {
    local lib
    for lib in $(otool -arch x86_64 -L "$1" | sed -n 's|^[[:space:]]*@rpath/\(libswift[A-Za-z]*\.dylib\).*|\1|p'); do
        if [ -f "$runtime/$lib" ] && [ ! -f "$contents/Frameworks/$lib" ]; then
            cp "$runtime/$lib" "$contents/Frameworks/"
            chmod 755 "$contents/Frameworks/$lib"
            bundle "$runtime/$lib"
        fi
    done
}
bundle "$work/x86_64"
test -f "$contents/Frameworks/libswiftCore.dylib"

codesign --force --sign - "$contents/Frameworks/"*.dylib
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
