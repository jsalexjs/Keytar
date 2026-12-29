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
    --component-plist "$stage/components.plist" --identifier local.keytar.WiiMIDI.pkg \
    --version 2.1.4 --ownership recommended "$stage/KeytarComponent.pkg"
cat > "$stage/resources/Welcome.txt" <<'TEXT'
Keytar 2.1

Play a Wii Rock Band 3 keyboard through your Mac’s MIDI instruments.

This installer places Keytar in the main Applications folder. It requires macOS 14 or later.

Quit Keytar before continuing. If you already have a copy in your personal Applications folder, it will remain there. Launch only one copy at a time.
TEXT
cat > "$stage/resources/Finish.txt" <<'TEXT'
Keytar is installed in Applications.

Open Keytar from the main Applications folder. Click the keyboard icon in the menu bar to check the receiver and MIDI status.

Connect the Wii USB receiver and switch on your keyboard. Choose a software instrument in your music app and enable Keytar MIDI Source if needed.

Use − and + to shift octaves. Slide on the touch strip to bend pitch and lift your finger to reset.
TEXT
cat > "$stage/Distribution.xml" <<XML
<installer-gui-script minSpecVersion="2">
  <title>Keytar 2.1</title>
  <welcome file="Welcome.txt"/>
  <conclusion file="Finish.txt"/>
  <options customize="never" require-scripts="false" hostArchitectures="$(uname -m)"/>
  <domains enable_localSystem="true" enable_currentUserHome="false" enable_anywhere="false"/>
  <volume-check><allowed-os-versions><os-version min="14.0"/></allowed-os-versions></volume-check>
  <choices-outline><line choice="keytar"/></choices-outline>
  <choice id="keytar" title="Keytar" visible="false"><pkg-ref id="local.keytar.WiiMIDI.pkg"/></choice>
  <pkg-ref id="local.keytar.WiiMIDI.pkg" version="2.1.4" onConclusion="none">KeytarComponent.pkg</pkg-ref>
</installer-gui-script>
XML
productbuild --distribution "$stage/Distribution.xml" --resources "$stage/resources" \
    --package-path "$stage" "$out/Keytar-2.1-$(uname -m).pkg"
