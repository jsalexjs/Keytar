import Foundation
import CoreMIDI

var decoder = Decoder()
var report = [UInt8](repeating: 0, count: 27)
func read() -> [Note] { report.withUnsafeBufferPointer { decoder.read($0) } }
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
    let lock = NSLock()
    var heard = [UInt8]()
    precondition(MIDIClientCreateWithBlock("Listener" as CFString, &listener, nil) == 0)
    let result = MIDIInputPortCreateWithBlock(listener, "Check" as CFString, &port) { list, _ in
        // The test sends one packet at a time.
        var packet = list.pointee.packet
        let count = Int(packet.length)
        lock.lock()
        withUnsafeBytes(of: &packet.data) { heard += $0.prefix(count) }
        lock.unlock()
    }
    precondition(result == 0)
    precondition(MIDIPortConnectSource(port, output.source, nil) == 0)
    func expect(_ bytes: [UInt8]) {
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline {
            lock.lock()
            let now = heard
            if now.count >= bytes.count { heard = [] }
            lock.unlock()
            if now.count >= bytes.count { precondition(now == bytes, "\(now)"); return }
            usleep(5000)
        }
        preconditionFailure("No MIDI received")
    }
    decoder = Decoder()
    report[8] = 248
    let on = read()
    report[8] = 0
    let off = read()
    precondition(output.send(on + off) == 0)
    expect([0x90, 72, 120, 0x80, 72, 0])
    report[15] = 115
    _ = read()
    precondition(output.send([], bend: decoder.bend) == 0)
    expect([0xE0, 127, 127])
    report[15] = 0
    _ = read()
    precondition(output.send([], bend: decoder.bend) == 0)
    expect([0xE0, 0, 64])
    // Largest possible message: every key released and struck again with a bend.
    let many = (0..<25).map { Note(pitch: 48 + $0, velocity: 0) } + (0..<25).map { Note(pitch: 60 + $0, velocity: 99) }
    precondition(output.send(many, bend: 0) == 0)
    expect([0xE0, 0, 0] + many.flatMap { $0.bytes })
    MIDIClientDispose(listener)
    output.stop()
    print("CoreMIDI loopback passed")
}
