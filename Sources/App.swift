import SwiftUI

@main
struct KeytarApp: App {
    @StateObject private var bridge = Bridge()
    var body: some Scene {
        MenuBarExtra {
            Panel(model: bridge)
        } label: {
            Image(systemName: "pianokeys").accessibilityLabel("Keytar, \(bridge.receiver)")
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var model: Bridge

    private func status(_ name: String, _ value: String, _ ready: Bool) -> some View {
        HStack {
            Circle().fill(ready ? Color.green : .orange).frame(width: 8, height: 8)
            Text(name)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Keytar").font(.title2.bold())
                Spacer()
                Button("Reconnect", systemImage: "arrow.clockwise", action: model.restart)
                    .buttonStyle(.borderless)
            }
            status("Wii receiver", model.receiver, model.streaming)
            status("Keytar MIDI Source", model.midiError == 0 ? "Ready" : "Error \(model.midiError)", model.midiError == 0)
            VStack(spacing: 10) {
                HStack {
                    Text(model.last.isEmpty ? "Waiting for keys" : model.last)
                    Spacer()
                    Text("\(model.count) played").foregroundStyle(.white.opacity(0.7))
                }.font(.callout.monospacedDigit())
                Piano(keys: model.keys)
            }
            .padding(12).foregroundStyle(.white)
            .background(Color(red: 0.08, green: 0.11, blue: 0.17), in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Text("Octave")
                Spacer()
                Button("Reset") { model.shift = 0 }.buttonStyle(.borderless).disabled(model.shift == 0)
                Text(String(format: "%+d", model.shift)).monospacedDigit().frame(width: 26)
                Stepper("Octave", value: $model.shift, in: -4...4).labelsHidden()
            }
            HStack {
                Text("Pitch bend")
                Spacer()
                Text(model.bend == 8192 ? "Center" : String(format: "%+.0f%%", Double(model.bend - 8192) / 81.92))
                    .monospacedDigit().foregroundStyle(.secondary)
            }
            Toggle("Fixed velocity (100)", isOn: $model.fixed).toggleStyle(.switch).controlSize(.small)
            Text(model.streaming ? "Use − and + or 1 and B to shift octaves. Slide to bend pitch and lift to reset." : "Plug in the Wii USB receiver, switch on the keyboard and pair it with the receiver.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack {
                Button("Release notes", action: model.silence)
                Spacer()
                Button("Quit Keytar") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }.padding(18).frame(width: 332)
    }
}

struct Piano: View {
    let keys: Set<Int>
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 15
            let white = [0,2,4,5,7,9,11,12,14,16,17,19,21,23,24]
            for natural in [true, false] {
                for key in 0...24 where white.contains(key) == natural {
                    let index = CGFloat(white.filter { $0 < key }.count)
                    let width = natural ? unit - 1.5 : unit * 0.64
                    let x = natural ? index * unit + 0.75 : index * unit - width / 2
                    let rect = CGRect(x: x, y: 0, width: width, height: natural ? size.height : size.height * 0.62)
                    let color: Color = keys.contains(key) ? .mint : natural ? .white : Color(white: 0.12)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                }
            }
        }.frame(height: 62).accessibilityLabel("\(keys.count) keys held")
    }
}
