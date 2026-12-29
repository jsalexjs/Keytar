import CoreMIDI
import Foundation

// Uses the original CoreMIDI packet calls, which work on every supported macOS version.
final class Output {
    static let name = "Keytar"
    private var client = MIDIClientRef()
    private(set) var source = MIDIEndpointRef()

    func start(name: String = Output.name) -> OSStatus {
        stop()
        let result = MIDIClientCreateWithBlock("Keytar" as CFString, &client, nil)
        guard result == 0 else { return result }
        return MIDISourceCreate(client, name as CFString, &source)
    }

    func send(_ notes: [Note], bend: Int? = nil) -> OSStatus {
        guard bend != nil || !notes.isEmpty else { return 0 }
        guard source != 0 else { return kMIDIUnknownEndpoint }
        var bytes = [UInt8]()
        if let bend = bend {
            // Pitch bend sends the low seven bits first.
            bytes += [0xE0, UInt8(bend & 127), UInt8(bend >> 7)]
        }
        for note in notes { bytes += note.bytes }
        // One MIDIPacketList holds a single packet of up to 256 bytes. 25 keys need at most 153.
        guard bytes.count <= 256 else { return kMIDIMessageSendErr }
        var list = MIDIPacketList()
        let packet = MIDIPacketListInit(&list)
        _ = MIDIPacketListAdd(&list, MemoryLayout<MIDIPacketList>.size, packet,
                              mach_absolute_time(), bytes.count, bytes)
        guard list.numPackets == 1 else { return kMIDIMessageSendErr }
        return MIDIReceived(source, &list)
    }

    func stop() {
        if source != 0 { MIDIEndpointDispose(source); source = 0 }
        if client != 0 { MIDIClientDispose(client); client = 0 }
    }
}
