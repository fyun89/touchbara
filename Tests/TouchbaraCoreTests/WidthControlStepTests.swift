import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The stepper of the width control: the values the stepper may show, the one unit an arrow press asks for, and
/// the step a shown value stands for. A press moves an item one unit in its own direction, so an item off the
/// grid or outside the range of its kind is never moved the wrong way by a press, and a press at an end asks for
/// nothing.
@Suite("Width control stepper")
struct WidthControlStepTests {
    /// One button at one width, alone on a 1200 point bar, and the stepper answers the control gives it.
    struct StepCase: CustomStringConvertible, Sendable {
        /// The width the item has, written by the config.
        let width: ItemWidth
        /// The values the stepper may show: its own units, one below when it may narrow, one above when it may
        /// widen.
        let stepperRange: ClosedRange<Int>
        /// The units a narrower press asks for, or nil at the narrow end.
        let narrower: Int?
        /// The units a wider press asks for, or nil at the wide end.
        let wider: Int?

        /// The case as text, so a failing expectation names the width.
        var description: String { "\(width)" }
    }

    /// Six widths of one button, each alone on a 1200 point bar, where every width the stepper offers fits.
    /// Expected: the values the stepper may show and the units each press asks for. Why: a button on an end of
    /// its range is shut on that side, a button in the middle may move either way by one unit, an off-grid width
    /// of 40 points moves up to 3 units and never down, a 20 point button below the range moves up only, and a
    /// 300 point button above the range moves down only (its narrower press asks for 13 units, and the draft
    /// takes that to the range top of 10).
    static let cases: [StepCase] = [
        StepCase(width: .fixed(38), stepperRange: 2...3, narrower: nil, wider: 3),
        StepCase(width: .fixed(82), stepperRange: 3...5, narrower: 3, wider: 5),
        StepCase(width: .fixed(214), stepperRange: 9...10, narrower: 9, wider: nil),
        StepCase(width: .fixed(40), stepperRange: 2...3, narrower: nil, wider: 3),
        StepCase(width: .fixed(20), stepperRange: 1...2, narrower: nil, wider: 2),
        StepCase(width: .fixed(300), stepperRange: 13...14, narrower: 13, wider: nil)
    ]

    /// One button at `width`, alone on a 1200 point bar, so every width the stepper offers fits and nothing is
    /// dropped.
    ///
    /// - Parameter width: the width the item has, written by the config.
    private static func session(of width: ItemWidth) throws -> EditSession {
        let item = BarItem(id: "item", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: width)
        return try EditFixtures.session(EditFixtures.config(functionKeys: [item]), width: 1200)
    }

    /// Input: each of the six cases above, alone on a 1200 point bar. Expected: the stepper range of the case,
    /// the units a narrower press asks for and the units a wider press asks for, each nil where the item is shut.
    /// Why: the stepper shows the range, so a press at an end has nowhere to go and the arrow of that end is shut.
    @Test(
        "the stepper shows one unit each way only where the item may move",
        arguments: WidthControlStepTests.cases)
    func theStepperShowsOneUnitEachWayOnlyWhereTheItemMayMove(_ testCase: StepCase) throws {
        let session = try Self.session(of: testCase.width)
        let control = try #require(WidthControl(session: session, id: "item"))
        #expect(control.stepperRange == testCase.stepperRange)
        #expect(control.targetUnits(for: .narrower) == testCase.narrower)
        #expect(control.targetUnits(for: .wider) == testCase.wider)
    }

    /// Input: each of the six cases above, where each press the control allows is written to the draft on its
    /// own. Expected: the write is applied, and the width it gives is narrower than the width the item had for a
    /// narrower press and wider for a wider one. Why: an arrow press must never move an item the wrong way, which
    /// is what an off-grid or wider-than-range item would do if a press were counted from the wrong side of its
    /// width.
    @Test(
        "a press writes a width on its own side of the width the item has",
        arguments: WidthControlStepTests.cases)
    func aPressWritesAWidthOnItsOwnSideOfTheWidthTheItemHas(_ testCase: StepCase) throws {
        let session = try Self.session(of: testCase.width)
        let control = try #require(WidthControl(session: session, id: "item"))
        let before = try #require(session.items.first).width.preferred
        for step in [WidthStep.narrower, WidthStep.wider] {
            guard let units = control.targetUnits(for: step) else { continue }
            var draft = session
            #expect(draft.resize("item", units: units) == .applied)
            let after = try #require(draft.items.first).width.preferred
            #expect(
                step == .narrower ? after < before : after > before,
                "a \(step) press from \(before) points wrote \(after) points")
        }
    }

    /// Input: the button "item" at 82 points alone on a 1200 point bar, and the values 4, 5 and 3 shown by its
    /// stepper. Expected: the value of the units asks for nothing, the value one unit above asks for a wider press,
    /// and the value one unit below asks for a narrower one. Why: the stepper tells a press apart from the units
    /// the item holds, so a shown value that did not move asks for no edit at all.
    @Test("a shown value asks for a press one unit away, and nothing at the units the item holds")
    func aShownValueAsksForOneUnitAwayAndNothingAtTheUnits() throws {
        let session = try Self.session(of: .fixed(82))
        let control = try #require(WidthControl(session: session, id: "item"))
        #expect(control.step(toStepperValue: 4) == nil)
        #expect(control.step(toStepperValue: 5) == .wider)
        #expect(control.step(toStepperValue: 3) == .narrower)
    }

    /// Input: a 75 point button "a" and a 60 point button "b" on a 323 point bar, which holds both with nothing
    /// dropped. Expected: the stepper shows 3 to 4 units, the wider press asks for nothing, and the narrower press
    /// asks for 3 units, which is 60 points and so narrower than the 75 points the item has. Why: the bar has no
    /// room for 5 units, so the item may not widen, while narrowing is never refused and moves an off-grid width down.
    @Test("a stepper on a full bar shuts the wide end of an off-grid item and narrows it by one unit")
    func aStepperOnAFullBarShutsTheWideEndOfAnOffGridItem() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a", width: 75), EditFixtures.button("b", width: 60)])
        let session = try EditFixtures.session(config, width: 323)
        #expect(session.droppedCount == 0, "the 323 point bar holds both items")
        let control = try #require(WidthControl(session: session, id: "a"))
        #expect(control.units == 4)
        #expect(control.stepperRange == 3...4)
        #expect(control.targetUnits(for: .wider) == nil)
        #expect(control.targetUnits(for: .narrower) == 3)
    }

    /// Input: five 60 point buttons a to e on a 400 point bar, which draws a, b and c and drops d and e, and the
    /// control of the dropped "d". Expected: the stepper shows 2 to 3 units, a wider press asks for nothing, and
    /// the narrower press asks for 2 units, which the draft writes as an applied edit. Why: a dropped item is still
    /// an item of the group, so it may narrow, which helps the bar fit it, and growing it would hide an item the
    /// bar draws, so it may not widen.
    @Test("a dropped item narrows by one unit and cannot widen")
    func aDroppedItemNarrowsByOneUnitAndCannotWiden() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
                EditFixtures.button("c", width: 60), EditFixtures.button("d", width: 60),
                EditFixtures.button("e", width: 60)
            ])
        let session = try EditFixtures.session(config, width: 400)
        #expect(session.droppedCount == 2, "the 400 point bar draws a, b and c")
        let control = try #require(WidthControl(session: session, id: "d"))
        #expect(control.stepperRange == 2...3)
        #expect(control.targetUnits(for: .wider) == nil)
        let narrower = try #require(control.targetUnits(for: .narrower))
        var draft = session
        #expect(draft.resize("d", units: narrower) == .applied, "a narrower width is never refused")
    }

    /// One key press at the stepper: its name, the Mac virtual key code, the three modifiers the rule reads, and the
    /// step the press asks for, which is nil where the press is passed on.
    struct KeyCase: CustomStringConvertible, Sendable {
        /// The name of the press, which a failing expectation prints.
        let name: String
        /// The Mac virtual key code of the pressed key.
        let keyCode: UInt16
        /// Whether Command is down.
        let command: Bool
        /// Whether Option is down.
        let option: Bool
        /// Whether Control is down.
        let control: Bool
        /// The step the press asks for, or nil where the press is passed on.
        let step: WidthStep?

        /// The case as text, so a failing expectation names the press.
        var description: String { name }
    }

    /// One key press of `keyCode` with the modifiers given, named `name`, and the step it asks for.
    ///
    /// - Parameters:
    ///   - name: the name of the press, which a failing expectation prints.
    ///   - keyCode: the Mac virtual key code of the pressed key.
    ///   - command: whether Command is down.
    ///   - option: whether Option is down.
    ///   - control: whether Control is down.
    ///   - step: the step the press asks for, or nil where the press is passed on.
    private static func keyPress(
        _ name: String, _ keyCode: UInt16, command: Bool = false, option: Bool = false,
        control: Bool = false, step: WidthStep? = nil
    ) -> KeyCase {
        KeyCase(name: name, keyCode: keyCode, command: command, option: option, control: control, step: step)
    }

    /// The key presses the stepper may get, each with the modifiers it carries. The up arrow is key code 126 and the
    /// down arrow 125; the left arrow 123, the right arrow 124, Return 36 and Delete 51 are the other keys named.
    static let keyCases: [KeyCase] = [
        keyPress("up arrow", 126, step: .wider),
        keyPress("down arrow", 125, step: .narrower),
        keyPress("up arrow with Command", 126, command: true),
        keyPress("down arrow with Option", 125, option: true),
        keyPress("down arrow with Control", 125, control: true),
        keyPress("up arrow with Command and Option", 126, command: true, option: true),
        keyPress(
            "down arrow with Command, Option and Control", 125, command: true, option: true, control: true),
        keyPress("left arrow", 123),
        keyPress("right arrow", 124),
        keyPress("Return", 36),
        keyPress("Delete", 51)
    ]

    /// Input: each key press of `keyCases` at the stepper, with the modifiers it carries. Expected: a bare up arrow
    /// asks for `.wider`, a bare down arrow asks for `.narrower`, and every other press asks for nothing, so the
    /// stepper passes it on. Why: a chord keeps the meaning it has elsewhere, such as Option-Command-Down, which moves
    /// a row in the Functions list, so the stepper must not take it for a press of one unit.
    @Test(
        "a bare arrow steps the stepper one unit, and every chord or other key is passed on",
        arguments: WidthControlStepTests.keyCases)
    func aBareArrowStepsTheStepperAndEveryChordOrOtherKeyIsPassedOn(_ keyCase: KeyCase) {
        let answer = WidthStepperKeyRule.step(
            keyCode: keyCase.keyCode, command: keyCase.command,
            option: keyCase.option, control: keyCase.control)
        #expect(answer == keyCase.step, "\(keyCase) asks for \(String(describing: answer))")
    }
}
