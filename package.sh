#!/bin/bash
set -eu
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
mkdir -p "$out"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/root" "$stage/resources"
./build.sh "$stage/root"
pkgbuild --analyze --root "$stage/root" "$stage/components.plist"
plutil -replace 0.BundleIsRelocatable -bool false "$stage/components.plist"
pkgbuild --root "$stage/root" --install-location /Applications \
    --component-plist "$stage/components.plist" --identifier io.github.jsalexjs.keytar.pkg \
    --version 2.2.5 --ownership recommended "$stage/KeytarComponent.pkg"
cat > "$stage/resources/Welcome.txt" <<'TEXT'
Keytar 2.2

Play a wireless game keyboard through your Mac’s MIDI instruments.

This installer places Keytar in the main Applications folder. It runs on Intel Macs with macOS 10.12 or later and Apple silicon Macs with macOS 11 or later.

Quit Keytar before continuing. If you already have a copy in your personal Applications folder, it will remain there. Launch only one copy at a time.
TEXT
cat > "$stage/resources/Finish.txt" <<'TEXT'
Keytar is installed in Applications.

Open Keytar from the main Applications folder. Click the piano icon in the menu bar to check the receiver and MIDI status.

Connect the USB receiver and switch on your keyboard. Choose a software instrument in your music app and enable the Keytar MIDI input if needed.

Use − and + to shift octaves. Slide on the touch strip to bend pitch and lift your finger to reset.
TEXT
cat > "$stage/Distribution.xml" <<XML
<installer-gui-script minSpecVersion="2">
  <title>Keytar 2.2</title>
  <welcome file="Welcome.txt"/>
  <conclusion file="Finish.txt"/>
  <options customize="never" require-scripts="false" hostArchitectures="x86_64,arm64"/>
  <domains enable_localSystem="true" enable_currentUserHome="false" enable_anywhere="false"/>
  <volume-check><allowed-os-versions><os-version min="10.12"/></allowed-os-versions></volume-check>
  <choices-outline><line choice="keytar"/></choices-outline>
  <choice id="keytar" title="Keytar" visible="false"><pkg-ref id="io.github.jsalexjs.keytar.pkg"/></choice>
  <pkg-ref id="io.github.jsalexjs.keytar.pkg" version="2.2.5" onConclusion="none">KeytarComponent.pkg</pkg-ref>
</installer-gui-script>
XML
productbuild --distribution "$stage/Distribution.xml" --resources "$stage/resources" \
    --package-path "$stage" "$out/Keytar-2.2-universal.pkg"
ditto -c -k --norsrc --noextattr --keepParent "$stage/root/Keytar.app" "$out/Keytar-2.2-universal.zip"
