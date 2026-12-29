import AppKit
import TouchbaraCore

/// The stepper of the Width control. An `NSStepper` does not answer the arrow keys by itself, so this one does: a
/// bare up arrow asks for one unit more and a bare down arrow for one unit less, within the range the stepper shows.
/// Each one sends the stepper's own action, as a click on its arrow does, so the tab handles both the same way.
/// Which key asks for which step is the rule `WidthStepperKeyRule`, in Core.
final class WidthStepper: NSStepper {
    /// Moves the value one unit for the step the key press asks for, and passes every other press on to the stepper,
    /// so a chord with Command, Option or Control keeps the meaning it has elsewhere.
    override func keyDown(with event: NSEvent) {
        guard let step = Self.step(for: event) else {
            super.keyDown(with: event)
            return
        }
        move(by: step == .wider ? 1 : -1)
    }

    /// The step the key press asks for, or nil when the press is passed on. Only the three modifiers the rule reads
    /// are counted, so every other modifier a press carries is left out of the question.
    private static func step(for event: NSEvent) -> WidthStep? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        return WidthStepperKeyRule.step(
            keyCode: event.keyCode, command: flags.contains(.command), option: flags.contains(.option),
            control: flags.contains(.control))
    }

    /// Moves the value by `delta` and sends the action once, when the new value stays in the range the stepper
    /// shows. At an end the arrow does nothing, as a shut arrow does not answer a click.
    ///
    /// - Parameters:
    ///   - delta: the change in units, which is one unit either way.
    private func move(by delta: Int) {
        let next = integerValue + delta
        guard next >= Int(minValue), next <= Int(maxValue) else { return }
        integerValue = next
        _ = sendAction(action, to: target)
    }
}

/// The Width control of the Selected item row: the caption "Width", the stepper that moves the selected item one
/// unit at a time, the value beside it ("4 units (82 pt)") and the Auto button. It shows the answer of
/// `WidthControl` and holds no rule of its own: the tab reads each press and each Auto press and hands them to
/// the draft. Main thread only.
final class FunctionsWidthControls: NSStackView {
    /// The point size of the caption and of the value, the size the rows of the lists are drawn at.
    private static let textSize: CGFloat = 11
    /// The gap in points between the parts of the control.
    private static let partGap: CGFloat = 6

    /// The stepper that moves the item one unit at a time. Its arrows are shut where the control shuts them, and
    /// the arrow keys move it once it has the keyboard.
    let stepper = WidthStepper()
    /// The Auto button, enabled only while the item has an explicit width of its own.
    let autoButton = NSButton(title: "Auto", target: nil, action: nil)
    /// The caption that names the stepper. VoiceOver reads the name from the stepper, so the caption stays silent.
    private let caption = NSTextField(labelWithString: "Width")
    /// The words of the value: the units and the points, as the control labels them. VoiceOver reads them as the
    /// stepper's value, so the label stays silent.
    private let valueLabel = NSTextField(labelWithString: "")

    /// The value the stepper shows now. A press leaves it one unit away from the units the item holds.
    var stepperValue: Int {
        stepper.integerValue
    }

    /// Builds the control in one row, with the caption, the stepper, the value and the Auto button in that order. It
    /// starts shut, with no item to show, until the tab applies the width control of the selected item.
    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = Self.partGap
        prepareParts()
        for part in [caption, stepper, valueLabel, autoButton] as [NSView] {
            addArrangedSubview(part)
        }
        apply(nil)
    }

    required init?(coder: NSCoder) {
        fatalError("FunctionsWidthControls is created in code only")
    }

    /// Shows `control`: the values the stepper may show, the units it stands on, the words of the value and whether
    /// Auto is enabled. A nil control, which no selected item has, shuts the stepper and Auto and clears the value.
    ///
    /// - Parameters:
    ///   - control: the width control of the selected item, or nil when the tab has no item to show.
    func apply(_ control: WidthControl?) {
        guard let control else {
            stepper.isEnabled = false
            valueLabel.stringValue = ""
            autoButton.isEnabled = false
            return
        }
        let range = control.stepperRange
        // The range is set before the value, so the stepper never clamps the units the item holds into a range it
        // does not show.
        stepper.minValue = Double(range.lowerBound)
        stepper.maxValue = Double(range.upperBound)
        stepper.integerValue = control.units
        stepper.isEnabled = range.lowerBound < range.upperBound
        stepper.setAccessibilityValue(control.label)
        valueLabel.stringValue = control.label
        autoButton.isEnabled = control.isAutoEnabled
    }

    /// The look and the words of the parts that do not change: the caption and the value in the row's text size,
    /// the stepper and the Auto button at the small size of a row of controls, and the accessible name of the stepper.
    private func prepareParts() {
        let font = NSFont.systemFont(ofSize: Self.textSize)
        caption.font = font
        valueLabel.font = font
        caption.setAccessibilityElement(false)
        valueLabel.setAccessibilityElement(false)
        stepper.controlSize = .small
        stepper.valueWraps = false
        stepper.setAccessibilityLabel("Width")
        autoButton.bezelStyle = .rounded
        autoButton.controlSize = .small
        autoButton.setAccessibilityLabel("Auto")
    }
}
