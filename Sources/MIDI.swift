import CoreMIDI
import Foundation

final class Output {
    private var client = MIDIClientRef()
    private(set) var source = MIDIEndpointRef()

    func start(name: String = "Keytar MIDI Source") -> OSStatus {
        stop()
        let result = MIDIClientCreateWithBlock("Keytar" as CFString, &client, nil)
        guard result == 0 else { return result }
        return MIDISourceCreateWithProtocol(client, name as CFString, ._1_0, &source)
    }

    func send(_ notes: [Note], bend: Int? = nil) -> OSStatus {
        guard bend != nil || !notes.isEmpty else { return 0 }
        guard source != 0 else { return kMIDIUnknownEndpoint }
        var list = MIDIEventList()
        return withUnsafeMutablePointer(to: &list) { pointer in
            let packet = MIDIEventListInit(pointer, ._1_0)
            var words = [UInt32]()
            if let bend {
                // MIDI 1.0 pitch bend sends the low seven bits first.
                words.append(0x20E00000 | UInt32((bend & 127) << 8) | UInt32(bend >> 7))
            }
            words += notes.map(\.word)
            guard words.count <= 64 else { return kMIDIMessageSendErr }
            _ = MIDIEventListAdd(pointer, MemoryLayout<MIDIEventList>.size,
                                   packet, mach_absolute_time(), words.count, words)
            return MIDIReceivedEventList(source, pointer)
        }
    }

    func stop() {
        if source != 0 { MIDIEndpointDispose(source); source = 0 }
        if client != 0 { MIDIClientDispose(client); client = 0 }
    }
}
