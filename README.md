# Keytar for Mac

A Swift 6 menu bar bridge for one Harmonix Rock Band 3 Wii keyboard receiver (USB 1BAD:3330). Requires macOS 14 or newer. The supplied build targets Apple silicon and is signed locally, without notarization.

## Play

1. Launch Keytar. Plug in the USB receiver before or after launching. Turn on the keyboard and pair it with the receiver if needed.
2. Click the piano icon in the menu bar. Connected means the USB receiver is sending reports. Play a key to confirm the wireless link. The miniature keyboard highlights held keys and the counter remembers taps. The menu bar always shows the same piano icon.
3. Select a software instrument track in GarageBand or another host. If the host filters inputs, enable **Keytar MIDI Source** on channel 1. Ready means the virtual source exists. The host supplies the sound.

The default range is MIDI 48–72. Use − or 1 to go down and + or B to go up, up to four octaves either way. Reset returns to the default range. Held notes retain their original pitches. The receiver supplies five velocity slots. Additional keys and missing velocities use 100. Fixed velocity sets all strikes to 100 and persists across launches.

Slide on the neck strip to send channel 1 pitch bend. The middle is neutral. Lift your finger to return to normal pitch. The panel shows the bend as a percentage of the receiving instrument’s pitch bend range. Choose an instrument that responds to pitch bend.

Release notes centers the bend and stops notes tracked by Keytar. Lift and press the keys again to resume. Reconnect rescans USB and retries failed MIDI setup. If the receiver is connected but the counter stays at zero, check batteries and pairing. If the counter increases silently, check the host's track, volume and MIDI inputs. Quit any older connector to avoid duplicate notes.

## Build and test

With Swift 6 and the Apple command line tools, run from this folder. Use a local temporary directory for signing because cloud-synced directories may add Finder attributes.

```sh
stage=$(mktemp -d)
./build.sh "$stage"
open "$stage/Keytar.app"
```

Quit any running copy before opening a rebuild. To test the decoder independently, run the following commands. The optional loopback test publishes a temporary MIDI source and sends a single key press and release followed by pitch bend and reset. Close listening instruments first if desired.

```sh
mkdir -p build
swiftc -swift-version 6 Sources/Decoder.swift Sources/MIDI.swift Tests/main.swift -o build/check
build/check
build/check --loopback
```

## Lineage

Modern Swift rewrite of Gregory Keeney's [Keytar MIDI Connector](https://github.com/timburks/Keytar-MIDI-Connector/tree/108122590d3cced97d319dbb9ab4b20dfcda541a). Original notice retained in LICENSE. The app reads complete 27-byte reports instead of relying on macOS element cookies. See [PlasticBand's Wii report layout](https://github.com/TheNathannator/PlasticBand/blob/main/Docs/Instruments/Pro%20Keyboard/PS3%20and%20Wii.md). The pedal and remaining game controls are unmapped.

## Installer

Run `./package.sh` on an Apple silicon Mac to build a local unsigned installer under build/. Quit Keytar first. The installer targets /Applications and leaves any copy in ~/Applications intact.
