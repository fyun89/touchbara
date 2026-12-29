import AppKit
import TouchbaraCore

/// The field that records a keyboard shortcut. Idle, it shows "Click to record" or the
/// shortcut it holds, with a clear button inside on the right; while it records, it shows "Press the keys…" with the
/// focus ring. A click or Space starts a recording. The next key press is the answer of `ShortcutRecorderRule`:
/// a key with its modifiers is the shortcut, Esc with no modifier cancels, and a modifier key alone records nothing.
///
/// While it records, the field takes every key press, since the window offers key equivalents to the views before the
/// menu, so Command-Q and Command-W are recorded and never performed, and Tab is recorded too. Main thread only.
final class ShortcutRecorderField: NSView {
    /// The shortcut the field shows, or nil when none is recorded.
    private(set) var shortcut: ButtonShortcut?
    /// True while the field waits for the next key press.
    private(set) var isRecording = false
    /// Called with the new shortcut when a press records one, and with nil when the clear button removes it.
    var onChange: ((ButtonShortcut?) -> Void)?
    /// Called when a recording starts (true) and when it ends (false), so the sheet can give up its default and cancel
    /// keys while the field takes every key press.
    var onRecordingChanged: ((Bool) -> Void)?

    /// The words of the field: the shortcut, or the placeholder while none is recorded or while it records.
    private let label = NSTextField(labelWithString: "")
    /// The clear button inside the field, shown while a shortcut is recorded and the field is not recording.
    let clearButton = NSButton(title: "", target: nil, action: nil)

    /// The height of the field, in points, which is the height of a text field of the sheet.
    private static let height: CGFloat = 24
    /// The corner radius of the field, in points, as a text field's bezel has it.
    private static let cornerRadius: CGFloat = 5
    /// The modifier keys in the order `KeyModifier` names them, paired with the flag of each.
    private static let flagModifiers: [(flag: NSEvent.ModifierFlags, modifier: KeyModifier)] = [
        (.command, .command), (.option, .option), (.control, .control), (.shift, .shift)
    ]

    /// Builds the field showing `shortcut`, which is nil for an empty one.
    init(shortcut: ButtonShortcut?) {
        super.init(frame: .zero)
        buildLayout()
        show(shortcut)
    }

    required init?(coder: NSCoder) {
        fatalError("ShortcutRecorderField is created in code only")
    }

    /// Shows `newShortcut` in the field. It does not end a recording in progress, since the sheet refreshes the field
    /// after every change of the draft, and a refresh must not cut a recording short.
    func show(_ newShortcut: ButtonShortcut?) {
        shortcut = newShortcut
        refreshWords()
    }

    override var acceptsFirstResponder: Bool {
        true
    }

    /// A click focuses the field and starts a recording.
    override func mouseDown(with event: NSEvent) {
        startRecording()
    }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    /// Leaving the field ends a recording without a change, so the old shortcut stays.
    override func resignFirstResponder() -> Bool {
        endRecording()
        needsDisplay = true
        return super.resignFirstResponder()
    }

    /// Every key press of the focused field comes here first. While it records, the press is answered and taken, so no
    /// key equivalent of the sheet or the menu runs. While it does not record, only Space starts one.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else { return false }
        if isRecording {
            answer(to: event)
            return true
        }
        guard Self.startsRecording(with: event) else { return false }
        startRecording()
        return true
    }

    override func keyDown(with event: NSEvent) {
        if !performKeyEquivalent(with: event) {
            super.keyDown(with: event)
        }
    }

    /// The field's own picture: a text field's background, with an accent stroke while it has focus.
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let focused = window?.firstResponder === self
        let lineWidth: CGFloat = focused ? 2 : 1
        let path = NSBezierPath(
            roundedRect: bounds.insetBy(dx: lineWidth / 2, dy: lineWidth / 2),
            xRadius: Self.cornerRadius, yRadius: Self.cornerRadius)
        NSColor.textBackgroundColor.setFill()
        path.fill()
        (focused ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }

    /// Builds the words and the clear button, and pins them inside the field.
    private func buildLayout() {
        label.font = NSFont.systemFont(ofSize: 13)
        label.lineBreakMode = .byTruncatingTail
        clearButton.image = NSImage(
            systemSymbolName: "xmark.circle.fill",
            accessibilityDescription: ButtonSheetWords.clearShortcutName)
        clearButton.isBordered = false
        clearButton.imagePosition = .imageOnly
        clearButton.setAccessibilityLabel(ButtonSheetWords.clearShortcutName)
        clearButton.target = self
        clearButton.action = #selector(clearPressed)
        for part in [label, clearButton] {
            part.translatesAutoresizingMaskIntoConstraints = false
            addSubview(part)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Self.height),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.trailingAnchor.constraint(lessThanOrEqualTo: clearButton.leadingAnchor, constant: -4),
            clearButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            clearButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            clearButton.widthAnchor.constraint(equalToConstant: 14),
            clearButton.heightAnchor.constraint(equalToConstant: 14)
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    /// The words of the field and its accessible name, which reads the shortcut or "empty", and the clear
    /// button, which shows only for a recorded shortcut that is not being recorded again.
    private func refreshWords() {
        let text = displayText
        label.stringValue = text
        label.textColor = shortcut == nil || isRecording ? .secondaryLabelColor : .labelColor
        clearButton.isHidden = shortcut == nil || isRecording
        setAccessibilityLabel(ButtonSheetWords.shortcutName(shortcut.map(Self.text(of:))))
        needsDisplay = true
    }

    /// The words the field shows now: the press words while it records, else the shortcut, else the idle words.
    private var displayText: String {
        if isRecording {
            return ButtonSheetWords.pressTheKeys
        }
        guard let shortcut else {
            return ButtonSheetWords.clickToRecord
        }
        return Self.text(of: shortcut)
    }

    /// Starts a recording. The field takes focus first, so its key presses reach it, and the sheet gives up its
    /// default and cancel keys. VoiceOver hears the press words. It is not private, so the sheet can start
    /// a recording at once, without a click. A field that cannot take focus starts nothing.
    func startRecording() {
        guard !isRecording, window?.makeFirstResponder(self) == true else { return }
        isRecording = true
        refreshWords()
        onRecordingChanged?(true)
        announce(ButtonSheetWords.pressTheKeys)
    }

    /// Ends a recording, and tells the sheet so it takes its keys back.
    private func endRecording() {
        guard isRecording else { return }
        isRecording = false
        refreshWords()
        onRecordingChanged?(false)
    }

    /// Answers one key press of a recording with the rule: a key with its modifiers is recorded, Esc cancels and a
    /// modifier key alone is ignored.
    private func answer(to event: NSEvent) {
        let modifiers = Self.modifiers(of: event.modifierFlags)
        switch ShortcutRecorderRule.answer(keyCode: event.keyCode, modifiers: modifiers) {
        case .record(let recorded):
            endRecording()
            record(recorded)
        case .cancel:
            endRecording()
        case .ignore:
            break
        }
    }

    /// Takes `recorded` as the shortcut, tells VoiceOver its value, and tells the sheet of the change.
    private func record(_ recorded: ButtonShortcut) {
        shortcut = recorded
        refreshWords()
        announce(Self.text(of: recorded))
        onChange?(recorded)
    }

    /// Asks VoiceOver to announce `text`. VoiceOver speaks it when it is on and does nothing otherwise. The
    /// request is posted for the application element, which the AppKit header names for an announcement.
    private func announce(_ text: String) {
        NSAccessibility.post(
            element: NSApplication.shared, notification: .announcementRequested,
            userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    /// The clear button: the shortcut goes, and the sheet hears of the change.
    @objc private func clearPressed() {
        endRecording()
        shortcut = nil
        refreshWords()
        onChange?(nil)
    }

    /// True when `event` starts a recording from the focused field, as `ShortcutRecorderRule` decides.
    private static func startsRecording(with event: NSEvent) -> Bool {
        ShortcutRecorderRule.startsRecording(
            keyCode: event.keyCode, modifiers: modifiers(of: event.modifierFlags))
    }

    /// The modifiers of `flags`, read from the four that a shortcut may carry, so Caps Lock and the rest are left out.
    static func modifiers(of flags: NSEvent.ModifierFlags) -> Set<KeyModifier> {
        Set(flagModifiers.filter { flags.contains($0.flag) }.map(\.modifier))
    }

    /// The text a shortcut is known by, in the menu order of its modifiers.
    private static func text(of shortcut: ButtonShortcut) -> String {
        ShortcutText.text(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers)
    }
}
