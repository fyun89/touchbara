/// The direction one arrow press of the width stepper asks an item to move in.
public enum WidthStep: Equatable, Sendable {
    /// One unit narrower, which the stepper's down arrow asks for.
    case narrower
    /// One unit wider, which the stepper's up arrow asks for.
    case wider
}

/// The stepper of the width control: the values the stepper may show, the units an arrow press asks for, and
/// the step a shown value stands for. A press moves the item one unit in the direction it points, and an end
/// the control shuts takes no press at all. Every answer is read from the control's own units and ends, so the
/// stepper and the draft agree.
extension WidthControl {
    /// The values the stepper may show: the units the item takes, one below them when the item may narrow, and
    /// one above them when it may widen. A stepper set to this range shuts its arrows at the ends the control
    /// shuts, and a press can move its value one unit only, so the value never shows a width no press asked for.
    public var stepperRange: ClosedRange<Int> {
        (canDecrease ? units - 1 : units)...(canIncrease ? units + 1 : units)
    }

    /// The units an arrow press in `step` asks the item to take: one unit fewer or more than the units the control
    /// holds, or nil when the item may not move that way from here. The draft takes the ask into the kind's range,
    /// so a narrower press on an item wider than its range asks for one unit less, and the draft writes the top
    /// of the range.
    ///
    /// The grid width one unit away on the press's side is always on that side of the item's width, since the
    /// units an item holds are the nearest grid units to its width. So a press never moves an off-grid item the
    /// wrong way.
    ///
    /// - Parameters:
    ///   - step: the direction of the press.
    /// - Returns: the units the press asks for, or nil at the end the press points to.
    public func targetUnits(for step: WidthStep) -> Int? {
        switch step {
        case .narrower:
            return canDecrease ? units - 1 : nil
        case .wider:
            return canIncrease ? units + 1 : nil
        }
    }

    /// The step a stepper that now shows `value` took from the units the control holds: `.wider` above them,
    /// `.narrower` below them, and nil when the stepper still shows them.
    ///
    /// - Parameters:
    ///   - value: the value the stepper shows.
    public func step(toStepperValue value: Int) -> WidthStep? {
        if value > units {
            return .wider
        }
        if value < units {
            return .narrower
        }
        return nil
    }
}

/// The key rule of the width stepper: which step a key press asks for. A bare up arrow asks for one unit wider and a
/// bare down arrow for one unit narrower. Every other press is passed on, so a chord with Command, Option or Control
/// keeps the meaning it has elsewhere (Option-Command-Down moves a row in the Functions list), and so does every other
/// key. The view reads the key event and applies the step it is given, so the rule of a key lives here.
public enum WidthStepperKeyRule {
    /// The Mac virtual key codes the rule reads, the codes of HIToolbox Events.h.
    private enum KeyCode {
        /// The up arrow, which asks for one unit wider.
        static let upArrow: UInt16 = 126
        /// The down arrow, which asks for one unit narrower.
        static let downArrow: UInt16 = 125
    }

    /// The step a key press asks for, or nil when the press is passed on to the stepper. `keyCode` is the Mac virtual
    /// key code of the pressed key, and `command`, `option` and `control` say whether those modifiers are down. Only a
    /// press with none of the three modifiers can step: the up arrow asks for `.wider` and the down arrow for
    /// `.narrower`. Any other press is nil.
    ///
    /// - Parameters:
    ///   - keyCode: the Mac virtual key code of the pressed key.
    ///   - command: whether Command is down.
    ///   - option: whether Option is down.
    ///   - control: whether Control is down.
    /// - Returns: the step the press asks for, or nil when the press is passed on.
    public static func step(keyCode: UInt16, command: Bool, option: Bool, control: Bool) -> WidthStep? {
        guard !command, !option, !control else { return nil }
        switch keyCode {
        case KeyCode.upArrow:
            return .wider
        case KeyCode.downArrow:
            return .narrower
        default:
            return nil
        }
    }
}
