// Wii Rock Band 3, 1BAD:3330. See README for report layout references.
struct Note: Equatable {
    let pitch: Int
    let velocity: Int // Zero denotes release.

    var word: UInt32 {
        let status: UInt32 = velocity == 0 ? 0x20800000 : 0x20900000
        return status | UInt32(pitch << 8) | UInt32(velocity)
    }
}

struct Decoder {
    var shift = 0
    var fixed = false
    private var buttons: UInt16 = 0
    private(set) var bend = 8192
    private var ignoreStripUntilLift = false
    private var mask: UInt32 = 0
    private var held = [Int: Int]()

    var keys: Set<Int> { Set(held.keys) }

    mutating func release(disconnect: Bool = false) -> [Note] {
        ignoreStripUntilLift = !disconnect && (ignoreStripUntilLift || bend != 8192)
        bend = 8192
        if disconnect { buttons = 0; mask = 0 }
        defer { held.removeAll() }
        return Set(held.values).sorted().map { Note(pitch: $0, velocity: 0) }
    }

    mutating func read(_ data: UnsafeBufferPointer<UInt8>) -> [Note] {
        guard data.count == 27 else { return [] }
        let controls = UInt16(data[0]) | UInt16(data[1]) << 8
        let edge = controls & ~buttons
        buttons = controls
        let lower = edge & 0x0101 != 0 // Minus or 1
        let raise = edge & 0x0204 != 0 // Plus or B
        if lower != raise { shift = min(4, max(-4, shift + (raise ? 1 : -1))) }

        // The receiver reports zero when the finger lifts, even with notes held.
        let strip = Int(data[15] & 127)
        if strip == 0 { ignoreStripUntilLift = false }
        if !ignoreStripUntilLift {
            switch strip {
            case 0, 58...62: bend = 8192
            case 1...57: bend = max(0, strip - 5) * 8192 / 53
            default: bend = 8192 + min(53, strip - 62) * 8191 / 53
            }
        }

        let next = UInt32(data[5]) << 24 | UInt32(data[6]) << 16
            | UInt32(data[7]) << 8 | UInt32(data[8] & 128)
        guard next != mask else { return [] }
        let previous = mask
        mask = next
        var events = [Note]()
        // Release the original pitches even if the octave changed while playing.
        for key in held.keys.sorted() where next & (0x80000000 >> key) == 0 {
            if let pitch = held.removeValue(forKey: key), !held.values.contains(pitch) {
                events.append(Note(pitch: pitch, velocity: 0))
            }
        }
        var slot = 0
        for key in 0...24 {
            let bit: UInt32 = 0x80000000 >> key
            guard next & bit != 0 else { continue }
            defer { slot += 1 }
            guard previous & bit == 0 else { continue }
            let pitch = 48 + shift * 12 + key
            let raw = slot < 5 ? Int(data[8 + slot] & 127) : 0
            if !held.values.contains(pitch) {
                events.append(Note(pitch: pitch, velocity: fixed || raw == 0 ? 100 : raw))
            }
            held[key] = pitch
        }
        return events
    }
}
