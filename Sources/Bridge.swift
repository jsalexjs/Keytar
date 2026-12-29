import AppKit
import IOKit.hid

// All HID callbacks run on the main run loop. The app owns this object until termination.
final class Bridge: NSObject {
    static let changed = Notification.Name("KeytarBridgeChanged")

    var receiver = "Searching…"
    var streaming = false
    var midiError: Int32 = 0
    var keys = Set<Int>()
    var last = ""
    private(set) var bend = 8192
    var count = 0
    var shift = 0 {
        didSet { decoder.shift = shift; notify() }
    }
    var fixed = UserDefaults.standard.bool(forKey: "fixedVelocity") {
        didSet {
            decoder.fixed = fixed
            UserDefaults.standard.set(fixed, forKey: "fixedVelocity")
            notify()
        }
    }
    private var decoder = Decoder()
    private let output = Output()
    private var manager: IOHIDManager?
    private var latest = 0.0

    override init() {
        super.init()
        decoder.fixed = fixed
        restart()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleepNow), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(stop), name: NSApplication.willTerminateNotification, object: nil)
        Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(checkReports), userInfo: nil, repeats: true)
    }

    @objc private func checkReports() {
        guard streaming, ProcessInfo.processInfo.systemUptime - latest > 2 else { return }
        offline("No reports")
    }

    private func notify() {
        NotificationCenter.default.post(name: Bridge.changed, object: self)
    }

    @objc private func sleepNow() { offline("Sleeping") }
    @objc private func wake() { restart() }

    @objc func restart() {
        closeInput()
        if output.source == 0 || midiError != 0 { midiError = output.start() }
        let m = IOHIDManagerCreate(nil, 0)
        manager = m
        IOHIDManagerSetDeviceMatching(m, ["VendorID": 0x1bad, "ProductID": 0x3330] as CFDictionary)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceRemovalCallback(m, { context, _, _, _ in
            Unmanaged<Bridge>.fromOpaque(context!).takeUnretainedValue().offline("Unplugged")
        }, context)
        IOHIDManagerRegisterDeviceMatchingCallback(m, { context, _, _, device in
            let bridge = Unmanaged<Bridge>.fromOpaque(context!).takeUnretainedValue()
            let code = IOHIDDeviceOpen(device, 0)
            if !bridge.streaming { bridge.receiver = code == 0 ? "Waiting for data" : "Access error \(code)" }
            bridge.notify()
        }, context)
        IOHIDManagerRegisterInputReportCallback(m, { context, result, _, _, _, bytes, length in
            let bridge = Unmanaged<Bridge>.fromOpaque(context!).takeUnretainedValue()
            guard result == 0, length == 27 else {
                if bridge.receiver != "Read error" { bridge.offline("Read error") }
                return
            }
            bridge.receive(UnsafeBufferPointer(start: bytes, count: length))
        }, context)
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let status = IOHIDManagerOpen(m, 0)
        if status != 0 { receiver = "Access error \(status)" }
        notify()
    }

    private func receive(_ data: UnsafeBufferPointer<UInt8>) {
        latest = ProcessInfo.processInfo.systemUptime
        let wasStreaming = streaming
        if !streaming { streaming = true; receiver = "Connected" }
        let before = (keys, bend, shift, wasStreaming)
        let events = decoder.read(data)
        if decoder.shift != shift { shift = decoder.shift }

        if keys != decoder.keys { keys = decoder.keys }
        transmit(events)
        for event in events where event.velocity > 0 {
            count += 1
            let names = ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
            last = "\(names[event.pitch % 12])\(event.pitch / 12 - 1)   ·   Velocity \(event.velocity)"
        }
        // Reports arrive constantly, so redraw only when something visible changed.
        if !events.isEmpty || before != (keys, bend, shift, streaming) { notify() }
    }

    private func transmit(_ events: [Note]) {
        let changed = bend != decoder.bend
        guard changed || !events.isEmpty else { return }
        let code = output.send(events, bend: changed ? decoder.bend : nil)
        if changed && code == 0 { bend = decoder.bend }
        if code != 0 { midiError = code }
    }

    @objc func silence() {
        transmit(decoder.release())
        keys = []
        notify()
    }

    private func offline(_ reason: String) {
        transmit(decoder.release(disconnect: true))
        streaming = false
        receiver = reason
        keys = []
        last = ""
        count = 0
        notify()
    }

    private func closeInput() {
        if let m = manager {
            IOHIDManagerUnscheduleFromRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(m, 0)
            manager = nil
        }
        offline("Unplugged")
    }

    @objc func stop() {
        closeInput()
        output.stop()
    }
}
