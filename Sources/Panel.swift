import AppKit

final class Panel: NSViewController {
    private let model: Bridge
    private let width: CGFloat = 296
    private let receiverDot = Dot()
    private let receiver = label(color: .secondaryLabelColor)
    private let midiDot = Dot()
    private let midi = label(color: .secondaryLabelColor)
    private let last = label(color: .white, digits: true)
    private let count = label(color: NSColor(white: 1, alpha: 0.7), digits: true)
    private let piano = Piano()
    private let octave = label(digits: true)
    private let stepper = NSStepper()
    private let bend = label(color: .secondaryLabelColor, digits: true)
    private let help = label(color: .secondaryLabelColor)
    private lazy var reset = Panel.button("Reset", target: self, action: #selector(resetOctave))
    private lazy var fixed = Panel.button("Fixed velocity (100)", target: self, action: #selector(toggleFixed), checkbox: true)

    init(model: Bridge) {
        self.model = model
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { return nil }

    private static func label(_ text: String = "", color: NSColor = .labelColor, digits: Bool = false) -> NSTextField {
        let field = NSTextField()
        field.stringValue = text
        field.isEditable = false
        field.isSelectable = false
        field.isBordered = false
        field.drawsBackground = false
        field.textColor = color
        field.font = .systemFont(ofSize: NSFont.systemFontSize)
        if digits, #available(macOS 10.11, *) {
            field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        }
        return field
    }

    private static func button(_ title: String, target: AnyObject?, action: Selector, checkbox: Bool = false) -> NSButton {
        let button = NSButton()
        button.title = title
        button.target = target
        button.action = action
        button.setButtonType(checkbox ? .switch : .momentaryPushIn)
        if !checkbox { button.bezelStyle = .rounded }
        return button
    }

    // Layout anchors do not exist before macOS 10.11.
    private func size(_ view: NSView, _ attribute: NSLayoutConstraint.Attribute, _ value: CGFloat) {
        NSLayoutConstraint(item: view, attribute: attribute, relatedBy: .equal, toItem: nil,
                           attribute: .notAnAttribute, multiplier: 1, constant: value).isActive = true
    }

    private func pin(_ view: NSView, to other: NSView, _ attribute: NSLayoutConstraint.Attribute, _ value: CGFloat) {
        NSLayoutConstraint(item: view, attribute: attribute, relatedBy: .equal, toItem: other,
                           attribute: attribute, multiplier: 1, constant: value).isActive = true
    }

    // Places the first views on the left and the rest on the right.
    private func row(_ left: [NSView], _ right: [NSView], width: CGFloat? = nil) -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        left.forEach { stack.addView($0, in: .leading) }
        right.forEach { stack.addView($0, in: .trailing) }
        size(stack, .width, width ?? self.width)
        return stack
    }

    override func loadView() {
        let title = Panel.label("Keytar")
        title.font = .boldSystemFont(ofSize: 17)
        let reconnect = Panel.button("Reconnect", target: model, action: #selector(Bridge.restart))
        stepper.minValue = -4
        stepper.maxValue = 4
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(step)
        stepper.setAccessibilityLabel("Octave")
        for button in [reconnect, reset] { button.bezelStyle = .rounded; button.controlSize = .small }

        let card = Card()
        let keys = NSStackView(views: [row([last], [count], width: width - 24), piano])
        keys.orientation = .vertical
        keys.spacing = 10
        keys.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(keys)
        size(piano, .width, width - 24)
        size(piano, .height, 62)
        size(card, .width, width)
        pin(keys, to: card, .leading, 12)
        pin(keys, to: card, .top, 12)
        pin(keys, to: card, .bottom, -12)

        help.textColor = .secondaryLabelColor
        help.font = .systemFont(ofSize: 12)
        help.lineBreakMode = .byWordWrapping
        help.preferredMaxLayoutWidth = width
        size(help, .width, width)
        let line = NSBox()
        line.boxType = .separator
        size(line, .width, width)
        let silence = Panel.button("Release notes", target: model, action: #selector(Bridge.silence))
        let quit = Panel.button("Quit Keytar", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.keyEquivalent = "q"
        quit.keyEquivalentModifierMask = .command

        let content = NSStackView(views: [
            row([title], [reconnect]),
            row([receiverDot, Panel.label("USB receiver")], [receiver]),
            row([midiDot, Panel.label("MIDI output")], [midi]),
            card,
            row([Panel.label("Octave")], [reset, octave, stepper]),
            row([Panel.label("Pitch bend")], [bend]),
            fixed, help, line,
            row([silence], [quit]),
        ])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 12
        content.edgeInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        view = content
        NotificationCenter.default.addObserver(self, selector: #selector(changed), name: Bridge.changed, object: model)
        refresh()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        refresh()
    }

    @objc private func changed() {
        if view.window != nil { refresh() }
    }

    @objc private func resetOctave() { model.shift = 0 }
    @objc private func step() { model.shift = stepper.integerValue }
    @objc private func toggleFixed() { model.fixed = fixed.state == .on }

    private func refresh() {
        receiverDot.ready = model.streaming
        receiver.stringValue = model.receiver
        midiDot.ready = model.midiError == 0
        midi.stringValue = model.midiError == 0 ? "Ready" : "Error \(model.midiError)"
        last.stringValue = model.last.isEmpty ? "Waiting for keys" : model.last
        count.stringValue = "\(model.count) played"
        piano.keys = model.keys
        octave.stringValue = String(format: "%+d", model.shift)
        stepper.integerValue = model.shift
        reset.isEnabled = model.shift != 0
        bend.stringValue = model.bend == 8192 ? "Center" : String(format: "%+.0f%%", Double(model.bend - 8192) / 81.92)
        fixed.state = model.fixed ? .on : .off
        help.stringValue = model.streaming
            ? "Use − and + or 1 and B to shift octaves. Slide to bend pitch and lift to reset."
            : "Plug in the USB receiver, switch on the keyboard and pair it with the receiver."
        preferredContentSize = view.fittingSize
    }
}

final class Dot: NSView {
    var ready = false { didSet { needsDisplay = true } }
    override var intrinsicContentSize: NSSize { return NSSize(width: 8, height: 8) }
    override func draw(_ dirtyRect: NSRect) {
        (ready ? NSColor.systemGreen : NSColor.systemOrange).setFill()
        NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 8, height: 8)).fill()
    }
}

final class Card: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor(red: 0.08, green: 0.11, blue: 0.17, alpha: 1).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
    }
}

final class Piano: NSView {
    var keys = Set<Int>() {
        didSet {
            guard keys != oldValue else { return }
            needsDisplay = true
            setAccessibilityLabel("\(keys.count) keys held")
        }
    }
    override var isFlipped: Bool { return true }

    override func draw(_ dirtyRect: NSRect) {
        let unit = bounds.width / 15
        let white = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
        let pressed = NSColor(red: 0.25, green: 0.85, blue: 0.75, alpha: 1)
        for natural in [true, false] {
            for key in 0...24 where white.contains(key) == natural {
                let index = CGFloat(white.filter { $0 < key }.count)
                let width = natural ? unit - 1.5 : unit * 0.64
                let x = natural ? index * unit + 0.75 : index * unit - width / 2
                let rect = NSRect(x: x, y: 0, width: width, height: natural ? bounds.height : bounds.height * 0.62)
                (keys.contains(key) ? pressed : natural ? .white : NSColor(white: 0.12, alpha: 1)).setFill()
                NSBezierPath(roundedRect: rect, xRadius: 2, yRadius: 2).fill()
            }
        }
    }
}
