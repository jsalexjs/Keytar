import Foundation
import CoreMIDI

var decoder = Decoder()
var report = [UInt8](repeating: 0, count: 27)
@MainActor func read() -> [Note] { report.withUnsafeBufferPointer { decoder.read($0) } }
for i in 0..<25 {
    report[8] = 120
    report[5+i/8] |= 128 >> (i%8)
    precondition(read() == [Note(pitch: 48+i, velocity: 120)])
    precondition(read().isEmpty)
    report = Array(repeating: 0, count: 27)
    precondition(read() == [Note(pitch: 48+i, velocity: 0)])
}
report[5] = 64
report[7] = 3
report[8...11] = [138,44,10,10]
precondition(read().map(\.velocity) == [10,44,10,10])
report[0] = 1
precondition(read().isEmpty && decoder.shift == -1)
precondition(read().isEmpty && decoder.shift == -1)
report[0] = 4
precondition(read().isEmpty && decoder.shift == 0)
decoder.shift = 4
precondition(decoder.release().map(\.pitch) == [49,70,71,72])
precondition(read().isEmpty)
report = Array(repeating: 0, count: 27)
precondition(read().isEmpty)
report[8] = 128
precondition(read() == [Note(pitch: 120, velocity: 100)])
precondition(decoder.release(disconnect: true).count == 1)
print("25 keys, velocity, buttons, held notes and release passed")

decoder = Decoder()
report = Array(repeating: 0, count: 27)
report[1] = 2
report[5] = 128
report[8] = 90
precondition(read() == [Note(pitch: 60, velocity: 90)])
precondition(read().isEmpty && decoder.shift == 1)
report[1] = 1
precondition(read().isEmpty && decoder.shift == 0)
for (position, expected) in [(5, 0), (60, 8192), (115, 16383), (0, 8192)] {
    report[15] = UInt8(position)
    precondition(read().isEmpty && decoder.bend == expected)
}
report[5] = 0
report[15] = 115
precondition(read() == [Note(pitch: 60, velocity: 0)])
precondition(decoder.release().isEmpty && decoder.bend == 8192)
precondition(read().isEmpty && decoder.bend == 8192)
report[15] = 0
_ = read()
report[15] = 5
precondition(read().isEmpty && decoder.bend == 0)
precondition(decoder.release(disconnect: true).isEmpty && decoder.bend == 8192)
report = Array(repeating: 0, count: 27)
print("Plus/minus, held pitch, strip and reset passed")

if CommandLine.arguments.contains("--loopback") {
    let output = Output()
    precondition(output.start(name: "Keytar verification") == 0)
    var listener = MIDIClientRef()
    var port = MIDIPortRef()
    let bent = DispatchSemaphore(value: 0)
    let centered = DispatchSemaphore(value: 0)
    let received = DispatchSemaphore(value: 0)
    precondition(MIDIClientCreateWithBlock("Listener" as CFString, &listener, nil) == 0)
    let result = MIDIInputPortCreateWithProtocol(listener, "Check" as CFString, ._1_0, &port) { @Sendable list, _ in
        let packet = list.pointee.packet
        if packet.words.0 == 0x20E07F7F { bent.signal() }
        if packet.words.0 == 0x20E00040 { centered.signal() }
        if packet.wordCount == 2 && packet.words.0 == 0x20904878 && packet.words.1 == 0x20804800 {
            received.signal()
        }
    }
    precondition(result == 0)
    precondition(MIDIPortConnectSource(port, output.source, nil) == 0)
    decoder = Decoder()
    report[8] = 248
    let on = read()
    report[8] = 0
    let off = read()
    precondition(output.send(on + off) == 0)
    precondition(received.wait(timeout: .now() + 3) == .success)
    report[15] = 115
    _ = read()
    precondition(output.send([], bend: decoder.bend) == 0)
    let didBend = bent.wait(timeout: .now() + 2)
    report[15] = 0
    _ = read()
    precondition(output.send([], bend: decoder.bend) == 0)
    precondition(centered.wait(timeout: .now() + 2) == .success && didBend == .success)
    MIDIClientDispose(listener)
    output.stop()
    print("CoreMIDI loopback passed")
}
