import CoreGraphics
import Testing

@testable import TouchbaraCore

/// An Auto button: a button with no width of its own, which takes the 60 point default button width.
///
/// - Parameter id: the id of the item.
private func autoButton(_ id: String) -> BarItem {
    BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])))
}

/// A session on two 60 point buttons, a and b, at `width`. The two need 308 points once the 148 point group
/// switch is counted, so a 348 point bar leaves 40 points spare and a 329 point bar hides "b".
///
/// - Parameter width: the bar width the fit checks use.
private func twoButtonSession(width: CGFloat) throws -> EditSession {
    let config = EditFixtures.config(
        functionKeys: [EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60)])
    return try EditFixtures.session(config, width: width)
}

/// A session on five 60 point buttons a to e at a 400 point bar, where the bar draws a, b and c and drops d
/// and e. Every call is a fresh session, so a test can hold the session an edit started from.
private func overfullSession() throws -> EditSession {
    let config = EditFixtures.config(
        functionKeys: [
            EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
            EditFixtures.button("c", width: 60), EditFixtures.button("d", width: 60),
            EditFixtures.button("e", width: 60)
        ])
    return try EditFixtures.session(config, width: 400)
}

/// A session on the function-key group of `config`, made with the 38 point pin, so every fit check counts
/// the pin beside the group switch, exactly where a bar of two or more groups draws it.
///
/// - Parameters:
///   - config: the document the draft starts from.
///   - width: the bar width the fit checks use.
private func pinned(_ config: ConfigDocument, width: CGFloat) throws -> EditSession {
    let session = EditSession(
        config: config, layer: PrebuiltGroups.functionKeys.id, barWidth: width,
        pinWidth: ItemDefaults.pinWidth)
    return try #require(session, "the config has no function-key group")
}

/// The width control of one item of the edit draft: the units the resize bar counts in, the label it shows
/// beside them, the two ends a drag may move the item to, and whether the item is Auto. The control reads
/// one session and one id, and an id the shown group does not hold has no control at all.
@Suite("Width control of one item")
struct WidthControlTests {
    /// One item at one explicit width on a 1200 point bar, and the control a bar must build for it.
    struct WidthCase: CustomStringConvertible, Sendable {
        /// The id of the item on the shown group.
        let id: String
        /// The kind of the item, which sets the range its units may take.
        let kind: ItemKind
        /// The width the config sets, which is always explicit here, so the item is Auto-enabled.
        let width: ItemWidth
        /// The units the item's preferred width reads back on the grid.
        let units: Int
        /// The label the control shows: the units, then the width the item asks for, in points.
        let label: String
        /// Whether a drag may narrow the item, which it may when the units are above the bottom of the range.
        let canDecrease: Bool
        /// Whether a drag may widen the item, which it may only below both the top of the range and the
        /// maximum the bar has room for.
        let canIncrease: Bool

        /// The case as text, so a failing expectation names the item and its width.
        var description: String { "\(id) at \(width)" }
    }

    /// The two ends of the three ranges, each item at an explicit width alone on a 1200 point bar: a 38 and
    /// a 214 point button, a 126 and a 434 point slider, and a 16 and a 258 point spacer. Expected: the
    /// units of each end, the label of the width the item has, a drag shut at the end it stands on and free
    /// at the other. Why: 1200 points leave room for every one of these items to grow, so the range alone
    /// stops the wide end, and a resize never moves an item past an end of its kind's range.
    static let rangeEnds: [WidthCase] = [
        WidthCase(
            id: "button", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(38),
            units: 2, label: "2 units (38 pt)", canDecrease: false, canIncrease: true),
        WidthCase(
            id: "button", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(214),
            units: 10, label: "10 units (214 pt)", canDecrease: true, canIncrease: false),
        WidthCase(
            id: "vol", kind: .slider(.outputVolume), width: .flexible(minimum: 120, preferred: 126),
            units: 6, label: "6 units (126 pt)", canDecrease: false, canIncrease: true),
        WidthCase(
            id: "vol", kind: .slider(.outputVolume), width: .flexible(minimum: 120, preferred: 434),
            units: 20, label: "20 units (434 pt)", canDecrease: true, canIncrease: false),
        WidthCase(
            id: "gap", kind: .spacer, width: .fixed(16), units: 1, label: "1 unit (16 pt)",
            canDecrease: false, canIncrease: true),
        WidthCase(
            id: "gap", kind: .spacer, width: .fixed(258), units: 12, label: "12 units (258 pt)",
            canDecrease: true, canIncrease: false)
    ]

    /// Four widths that are not a plain grid width of their kind, each alone on a 1200 point bar: a 40 and
    /// a 75 point button, a 300 point button outside the button range, and a 20 point button below it.
    /// Expected: the units each width reads back, the label of the width the item really has, and the two
    /// ends a drag may move. Why: the units are read back from the item's preferred width, so a hand-set
    /// width answers the units it really is, and an item wider than its own range is shut at the wide end
    /// while a narrower item is still free to grow.
    static let offGrid: [WidthCase] = [
        WidthCase(
            id: "narrow", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(40),
            units: 2, label: "2 units (40 pt)", canDecrease: false, canIncrease: true),
        WidthCase(
            id: "hand", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(75),
            units: 4, label: "4 units (75 pt)", canDecrease: true, canIncrease: true),
        WidthCase(
            id: "too-wide", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(300),
            units: 14, label: "14 units (300 pt)", canDecrease: true, canIncrease: false),
        WidthCase(
            id: "tiny", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(20),
            units: 1, label: "1 unit (20 pt)", canDecrease: false, canIncrease: true)
    ]

    /// A number of units and the text a bar shows for it.
    struct UnitsTextCase: CustomStringConvertible, Sendable {
        /// The units the text is built for.
        let units: Int
        /// The text the bar shows: the number, and the word "unit" when the number is one and "units"
        /// for any other number.
        let text: String

        /// The case as text, so a failing expectation names the units.
        var description: String { "\(units) units" }
    }

    /// Three numbers of units, one of them singular. Expected: the word of the unit agrees with the number
    /// every time. Why: the label names a count, and a count of one must not read "1 units".
    static let unitTexts: [UnitsTextCase] = [
        UnitsTextCase(units: 1, text: "1 unit"),
        UnitsTextCase(units: 2, text: "2 units"),
        UnitsTextCase(units: 14, text: "14 units")
    ]

    /// Input: an Auto button "auto" alone on a 1200 point bar. Expected: 3 units, the label "3 units
    /// (60 pt)", free to narrow and free to widen, and not Auto-enabled. Why: a button with no width of its
    /// own takes the 60 point default, which is 3 grid units, and 3 units sit between the ends of the
    /// button range, 2 and 10, so a drag may move it either way, while an Auto item holds no explicit width.
    @Test("an Auto button answers the units of the default button width")
    func anAutoButtonAnswersTheUnitsOfTheDefaultButtonWidth() throws {
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [autoButton("auto")]), width: 1200)
        let control = try #require(WidthControl(session: session, id: "auto"))
        #expect(control.units == 3)
        #expect(control.label == "3 units (60 pt)")
        #expect(control.canDecrease == true)
        #expect(control.canIncrease == true)
        #expect(control.isAutoEnabled == false)
    }

    /// Input: the six cases above, each item alone on a 1200 point bar with an explicit width. Expected: the
    /// units of the case, its label, the two ends it answers, and Auto-enabled. Why: a control at an end of
    /// the range shuts the drag on that side, since a resize clamps the units into the range, and an explicit
    /// width is what makes the Auto mark on.
    @Test(
        "the ends of a kind's range answer the units, the label and the two ends",
        arguments: WidthControlTests.rangeEnds)
    func theEndsOfAKindsRangeAnswerTheControl(_ testCase: WidthCase) throws {
        let item = BarItem(id: testCase.id, kind: testCase.kind, width: testCase.width)
        let session = try EditFixtures.session(EditFixtures.config(functionKeys: [item]), width: 1200)
        let control = try #require(WidthControl(session: session, id: testCase.id))
        #expect(control.units == testCase.units)
        #expect(control.label == testCase.label)
        #expect(control.canDecrease == testCase.canDecrease)
        #expect(control.canIncrease == testCase.canIncrease)
        #expect(control.isAutoEnabled == true)
    }

    /// Input: an Auto spacer alone on a 1200 point bar. Expected: 1 unit, the label "1 unit (16 pt)", shut
    /// at the narrow end, free to widen, and not Auto-enabled. Why: the plain spacer is 16 points, one grid
    /// unit, so the label counts one unit in the singular, and an Auto item holds no explicit width.
    @Test("an Auto spacer answers one unit and the singular label")
    func anAutoSpacerAnswersOneUnitAndTheSingularLabel() throws {
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: [EditFixtures.spacer("gap")]), width: 1200)
        let control = try #require(WidthControl(session: session, id: "gap"))
        #expect(control.units == 1)
        #expect(control.label == "1 unit (16 pt)")
        #expect(control.canDecrease == false)
        #expect(control.canIncrease == true)
        #expect(control.isAutoEnabled == false)
    }

    /// Input: the four cases above, each button alone on a 1200 point bar with an explicit width. Expected:
    /// the units the width reads back, the label of the width the item really has, and the two ends a drag
    /// may move. Why: a hand-set width is answered by the units it really is, even outside the range of its
    /// kind, so a 300 point button reads 14 units and is shut at the wide end, and a 20 point button reads
    /// 1 unit and is still free to grow, which is what a drag shows on its first move.
    @Test("an off-grid width answers the units it really is", arguments: WidthControlTests.offGrid)
    func anOffGridWidthAnswersTheUnitsItReallyIs(_ testCase: WidthCase) throws {
        let item = BarItem(id: testCase.id, kind: testCase.kind, width: testCase.width)
        let session = try EditFixtures.session(EditFixtures.config(functionKeys: [item]), width: 1200)
        let control = try #require(WidthControl(session: session, id: testCase.id))
        #expect(control.units == testCase.units)
        #expect(control.label == testCase.label)
        #expect(control.canDecrease == testCase.canDecrease)
        #expect(control.canIncrease == testCase.canIncrease)
        #expect(control.isAutoEnabled == true)
    }

    /// Input: a 40.5 point button "half" alone on a 1200 point bar. Expected: 2 units and the label
    /// "2 units (40.5 pt)". Why: the label and the spacer title write one width by one rule, so a width with
    /// a decimal part keeps it, and a label that rounded it to "41" would show two point values for one
    /// spacer, the title reading "40.5 pt" and the bar reading "41 pt".
    @Test("a width with a decimal part keeps the decimal part in the label")
    func aWidthWithADecimalPartKeepsTheDecimalPartInTheLabel() throws {
        let item = BarItem(
            id: "half", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(40.5))
        let session = try EditFixtures.session(EditFixtures.config(functionKeys: [item]), width: 1200)
        let control = try #require(WidthControl(session: session, id: "half"))
        #expect(control.units == 2)
        #expect(control.label == "2 units (40.5 pt)")
    }

    /// Input: two 60 point buttons a and b on a 348 point bar, where the two need 308 points and 40 are
    /// spare, with "a" widened to 4 units, and the same pair on a 329 point bar, where 4 units need 22
    /// points of the 21 the bar has spare. Expected: 3 units and free to widen on the 348 point bar, 4 units
    /// with the label "4 units (82 pt)" and shut at the wide end once "a" is widened there, and 3 units
    /// shut at the wide end on the 329 point bar, with "a" free to narrow everywhere. Why: the bar limit
    /// counts beside the top of the kind's range, so an item is never offered a width that would hide the
    /// item drawn beside it.
    @Test("the bar limit counts beside the top of the range")
    func theBarLimitCountsBesideTheTopOfTheRange() throws {
        var roomy = try twoButtonSession(width: 348)
        let beforeWidening = try #require(WidthControl(session: roomy, id: "a"))
        #expect(beforeWidening.units == 3)
        #expect(beforeWidening.label == "3 units (60 pt)")
        #expect(beforeWidening.canDecrease == true)
        #expect(beforeWidening.canIncrease == true)
        #expect(roomy.resize("a", units: 4) == .applied)
        let widened = try #require(WidthControl(session: roomy, id: "a"))
        #expect(widened.units == 4)
        #expect(widened.label == "4 units (82 pt)")
        #expect(widened.canDecrease == true)
        #expect(
            widened.canIncrease == false,
            "5 units are 104 points, 22 more than the 18 points the 348 point bar has spare now")
        let tight = try twoButtonSession(width: 329)
        let noRoom = try #require(WidthControl(session: tight, id: "a"))
        #expect(noRoom.units == 3)
        #expect(noRoom.label == "3 units (60 pt)")
        #expect(noRoom.canDecrease == true)
        #expect(
            noRoom.canIncrease == false,
            "4 units are 82 points, 22 more than the 21 points the 329 point bar has spare")
    }

    /// Input: a 75 point button "a" and a 60 point button "b" on a 323 point bar, where the two fill the bar
    /// exactly and nothing is dropped. Expected: 4 units, the label "4 units (75 pt)", free to narrow, and
    /// shut at the wide end, in step with `maxUnits(for: "a")` answering 3. Why: 75 points read back as the
    /// 4 units of 82 points, which is wider than the item has, while 4 units would also need room the full
    /// bar has none of, so the control answers the width the item has and refuses to grow it.
    @Test("an off-grid width on a full bar reads back its units and stays shut")
    func anOffGridWidthOnAFullBarReadsBackItsUnitsAndStaysShut() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a", width: 75), EditFixtures.button("b", width: 60)])
        let session = try EditFixtures.session(config, width: 323)
        #expect(session.droppedCount == 0, "the two items fill the 323 point bar exactly")
        let control = try #require(WidthControl(session: session, id: "a"))
        #expect(control.units == 4)
        #expect(control.label == "4 units (75 pt)")
        #expect(session.maxUnits(for: "a") == 3)
        #expect(control.canDecrease == true)
        #expect(control.canIncrease == false)
        #expect(
            control.canIncrease == (control.units < (session.maxUnits(for: "a") ?? 0)),
            "the control agrees with the maximum the session answers")
    }

    /// Input: the five buttons of the overfull 400 point bar, where the bar draws a, b and c and drops d and
    /// e, and the control of the dropped "d". Expected: a control, 3 units, the label "3 units (60 pt)", free
    /// to narrow and shut at the wide end. Why: a dropped item is still an item of the group, so it has a
    /// control, and it cannot widen, since growing it takes room from the items the bar draws and would hide
    /// one, so the width it has today is the widest it may be.
    @Test("a dropped item still has a control, and cannot widen")
    func aDroppedItemStillHasAControlAndCannotWiden() throws {
        let session = try overfullSession()
        #expect(session.droppedCount == 2, "the 400 point bar draws a, b and c")
        let control = try #require(WidthControl(session: session, id: "d"))
        #expect(control.units == 3)
        #expect(control.label == "3 units (60 pt)")
        #expect(control.canDecrease == true)
        #expect(control.canIncrease == false)
    }

    /// Input: two 60 point buttons a and b on a 348 point bar, with "a" set to Auto and then to 3 units.
    /// Expected: the control of "a" Auto-enabled while the config holds its 60 points, then Auto with 3 units
    /// and no longer Auto-enabled once the width is taken out, then Auto-enabled again once a number writes
    /// the width back. Why: the Auto mark is the one thing a resize changes without moving an item, and it
    /// follows the draft: a number is always explicit, even when it is the width the item had.
    @Test("the Auto mark follows the draft")
    func theAutoMarkFollowsTheDraft() throws {
        var session = try twoButtonSession(width: 348)
        let explicit = try #require(WidthControl(session: session, id: "a"))
        #expect(explicit.isAutoEnabled == true)
        #expect(session.resize("a", units: nil) == .applied)
        let auto = try #require(WidthControl(session: session, id: "a"))
        #expect(auto.isAutoEnabled == false)
        #expect(auto.units == 3)
        #expect(auto.label == "3 units (60 pt)")
        #expect(session.resize("a", units: 3) == .applied)
        let number = try #require(WidthControl(session: session, id: "a"))
        #expect(number.isAutoEnabled == true)
    }

    /// Input: the defaults on a 1200 point bar with function-keys shown, and the ids "zzz", "group-switch",
    /// "pin" and "play", which the shown group holds no item with. Expected: no control for any of the four.
    /// Why: the control describes the item of the shown group only, so an id of another group has none, and
    /// the ids the bar draws itself are not items of a group at all.
    @Test("an id the shown group does not hold has no control")
    func anIDTheShownGroupDoesNotHoldHasNoControl() throws {
        let session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        // "play" is an item, but of the media-keys group, which the bar does not show now.
        for id in ["zzz", "group-switch", "pin", "play"] {
            #expect(WidthControl(session: session, id: id) == nil, "no item of the shown group is '\(id)'")
        }
    }

    /// Input: the defaults on a 1200 point bar with function-keys shown, the control of "esc" built once on a
    /// session with no pin width and once on a session made with the 38 point pin the bar draws beside the
    /// group switch. Expected: the same control both times, "3 units (60 pt)" at 3 units, free to widen. Why:
    /// the pin takes room, so it can only lower the maximum units, and the default row leaves the pin room to
    /// spare, so nothing about the pin changes the answer for an item of the default config.
    @Test("a pinned bar leaves the answer for an item alone when the bar has room")
    func aPinnedBarLeavesTheAnswerForAnItemAloneWhenTheBarHasRoom() throws {
        let plain = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let withPin = try pinned(ConfigDocument.defaults, width: 1200)
        let plainControl = try #require(WidthControl(session: plain, id: "esc"))
        let pinnedControl = try #require(WidthControl(session: withPin, id: "esc"))
        #expect(plainControl == pinnedControl, "the pin leaves the control of esc as it was")
        #expect(pinnedControl.units == 3)
        #expect(pinnedControl.label == "3 units (60 pt)")
        #expect(pinnedControl.canDecrease == true)
        #expect(pinnedControl.canIncrease == true)
    }

    /// Input: the numbers of units of the three cases above. Expected: the word of the unit agrees with the
    /// number every time, "1 unit" for one and "14 units" for fourteen. Why: the label names a count, and a
    /// count of one must not read "1 units".
    @Test(
        "a number of units is written with the word that matches it",
        arguments: WidthControlTests.unitTexts)
    func aNumberOfUnitsIsWrittenWithTheWordThatMatchesIt(_ testCase: UnitsTextCase) {
        #expect(WidthControl.unitsText(testCase.units) == testCase.text)
    }

    /// Input: two controls built from one session for one item, and two controls of two items of different
    /// widths on one bar, a 38 point and a 60 point button. Expected: the two controls of the same item are
    /// equal, and the two controls of different items are not. Why: a control is a value of what the bar
    /// shows for one item, so equality compares the units, the label and the two ends, and two items of
    /// different widths never answer the same control.
    @Test("two controls of one item are equal, and two items of different widths are not")
    func twoControlsOfOneItemAreEqual() throws {
        let session = try twoButtonSession(width: 348)
        let first = try #require(WidthControl(session: session, id: "a"))
        let second = try #require(WidthControl(session: session, id: "a"))
        #expect(first == second)
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("narrow", width: 38), EditFixtures.button("wide", width: 60)])
        let mixed = try EditFixtures.session(config, width: 1200)
        let narrow = try #require(WidthControl(session: mixed, id: "narrow"))
        let wider = try #require(WidthControl(session: mixed, id: "wide"))
        #expect(narrow != wider)
    }
}
