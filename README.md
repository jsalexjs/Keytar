# Keytar for Mac

Play a wireless 25-key game keyboard as a MIDI instrument on your Mac. Keytar is a menu bar app for one specific USB receiver, with vendor ID `1BAD` and product ID `3330`. To check yours, plug it in and look under USB in System Information.

**Compatible hardware:** the wireless keyboard made for Rock Band 3 on Wii. Versions for other consoles use different receivers and will not work.

One universal app covers both kinds of Mac:

| Mac | Oldest macOS |
|---|---|
| Intel | 10.10 Yosemite |
| Apple silicon | 11 Big Sur |

It has been run on macOS 27 only, on Apple silicon and with the Intel version under Rosetta. Older versions are targeted but untested, so reports are welcome.

## Install

Download the installer from [Releases](https://github.com/jsalexjs/Keytar/releases). It is not notarized, so macOS blocks it the first time. On macOS 15 or newer, try to open it, then go to System Settings > Privacy & Security and choose Open Anyway. On older versions, Control-click the installer and choose Open.

## Play

1. Launch Keytar. Plug in the USB receiver before or after launching. Turn on the keyboard and pair it with the receiver if needed.
2. Click the piano icon in the menu bar. Connected means the USB receiver is sending reports. Play a key to confirm the wireless link. The miniature keyboard highlights held keys and the counter remembers taps. The menu bar always shows the same piano icon.
3. Select a software instrument track in GarageBand or another host. If the host filters inputs, enable **Keytar** on channel 1. Ready means the MIDI output exists. Version 2.1 and earlier used a different name, so select the input again after updating. The host supplies the sound.

The default range is MIDI 48–72. Use − or 1 to go down and + or B to go up, up to four octaves either way. Reset returns to the default range. Held notes retain their original pitches. The receiver supplies five velocity slots. Additional keys and missing velocities use 100. Fixed velocity sets all strikes to 100 and persists across launches.

Slide on the neck strip to send channel 1 pitch bend. The middle is neutral. Lift your finger to return to normal pitch. The panel shows the bend as a percentage of the receiving instrument’s pitch bend range. Choose an instrument that responds to pitch bend.

Release notes centers the bend and stops notes tracked by Keytar. Lift and press the keys again to resume. Reconnect rescans USB and retries failed MIDI setup. If the receiver is connected but the counter stays at zero, check batteries and pairing. If the counter increases silently, check the host's track, volume and MIDI inputs. Quit any older connector to avoid duplicate notes.

## Build and test

With the Apple command line tools (Swift 6 compiler), run from this folder. Use a local temporary directory for signing because cloud-synced directories may add Finder attributes.

```sh
stage=$(mktemp -d)
./build.sh "$stage"
open "$stage/Keytar.app"
```

Quit any running copy before opening a rebuild. To test the decoder independently, run the following commands. The optional loopback test publishes a temporary MIDI source and sends a single key press and release followed by pitch bend and reset. Close listening instruments first if desired.

```sh
mkdir -p build
swiftc -swift-version 5 Sources/Decoder.swift Sources/MIDI.swift Tests/main.swift -o build/check
build/check
build/check --loopback
```

## Credits

Report layout from the community [PlasticBand documentation](https://github.com/TheNathannator/PlasticBand). The idea of bridging this receiver to MIDI on a Mac comes from Gregory Keeney's 2011 [Keytar MIDI Connector](https://github.com/timburks/Keytar-MIDI-Connector). Keytar contains none of its code. The pedal and remaining game controls are unmapped.

## Installer

Run `./package.sh` to build an unsigned universal installer and a zipped copy of the app under build/. Quit Keytar first. The installer targets /Applications and leaves any copy in ~/Applications intact.

## Trademarks

Keytar is an independent project. It is not affiliated with, endorsed by or sponsored by Nintendo, Harmonix or any other company. Wii is a trademark of Nintendo and Rock Band is a trademark of Harmonix. The names appear here only to say which hardware works. Keytar includes no code, artwork, sounds or firmware from either company.

## License

[MIT](LICENSE). The app also bundles Apple's Swift runtime libraries, which are licensed under [Apache 2.0 with the Runtime Library Exception](https://www.swift.org/LICENSE.txt).
