import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let bridge = Bridge()
    private let popover = NSPopover()
    private var item: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.item = item
        item.button?.image = pianoIcon()
        item.button?.target = self
        item.button?.action = #selector(toggle)
        popover.behavior = .transient
        popover.contentViewController = Panel(model: bridge)
        NotificationCenter.default.addObserver(self, selector: #selector(describe), name: Bridge.changed, object: bridge)
        describe()
    }

    // Opening the app again, for example from Finder, shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { toggle() }
        return false
    }

    @objc private func toggle() {
        guard let button = item?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    @objc private func describe() {
        item?.button?.setAccessibilityLabel("Keytar, \(bridge.receiver)")
    }

    private func pianoIcon() -> NSImage {
        if #available(macOS 11, *),
           let symbol = NSImage(systemSymbolName: "pianokeys", accessibilityDescription: "Keytar") {
            return symbol
        }
        // SF Symbols do not exist before macOS 11.
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            let frame = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 3.5, width: 15, height: 11), xRadius: 2, yRadius: 2)
            frame.lineWidth = 1
            frame.stroke()
            for x: CGFloat in [6, 11] {
                NSRect(x: x, y: 10, width: 1, height: 4).fill()
                NSRect(x: x - 1, y: 4, width: 3, height: 6).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
