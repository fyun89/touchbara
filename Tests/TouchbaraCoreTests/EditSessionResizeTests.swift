import CoreGraphics
import Testing

@testable import TouchbaraCore

/// An Auto button: a button with no width of its own, which takes the 60 point default
/// button width.
///
/// - Parameter id: the id of the item.
private func autoButton(_ id: String) -> BarItem {
    BarItem(id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])))
}

/// The item `id` of the group `group` in `config`, or a failed test when the config has
/// no such group, or the group holds no item with that id.
///
/// - Parameters:
///   - id: the id of the item.
///   - group: the group to read.
///   - config: the document to read.
private func item(_ id: String, in group: GroupID, of config: ConfigDocument) throws -> BarItem {
    let items = try #require(config.items(for: group), "the config has no group '\(group.rawValue)'")
    return try #require(items.first { $0.id == id }, "group '\(group.rawValue)' has no item '\(id)'")
}

/// The item `id` on the shown group of `session`, or a failed test when the shown group
/// holds no item with that id.
///
/// - Parameters:
///   - id: the id of the item.
///   - session: the session whose shown group is read.
private func shown(_ id: String, in session: EditSession) throws -> BarItem {
    try #require(session.items.first { $0.id == id }, "the shown group has no item '\(id)'")
}

/// A session on the function-key group of `config`, made with the 38 point pin, so every
/// fit check counts the pin beside the group switch, exactly where a bar of two or more
/// groups draws it.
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

/// A session on two 60 point buttons, a and b, at `width`. The two need 308 points once
/// the 148 point group switch is counted, so a 348 point bar leaves 40 points spare and a
/// 329 point bar hides "b".
///
/// - Parameter width: the bar width the fit checks use.
private func twoButtonSession(width: CGFloat) throws -> EditSession {
    let config = EditFixtures.config(
        functionKeys: [EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60)])
    return try EditFixtures.session(config, width: width)
}

/// A session on five 60 point buttons a to e at a 400 point bar, where the bar draws a, b
/// and c and drops d and e. Every call is a fresh session, so a test can hold the session
/// an edit started from.
private func overfullSession() throws -> EditSession {
    let config = EditFixtures.config(
        functionKeys: [
            EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
            EditFixtures.button("c", width: 60), EditFixtures.button("d", width: 60),
            EditFixtures.button("e", width: 60)
        ])
    return try EditFixtures.session(config, width: 400)
}

/// Resizing is the one edit that changes an item without moving it: it writes a width and
/// nothing else. These tests pin the width a session writes, the widths it refuses, and
/// the units it reads back.
@Suite("Resizing an item on the edit draft")
struct EditSessionResizeTests {
    /// A kind's item asked for a number of units, and the fixed width the resize must
    /// write.
    struct ClampedCase: CustomStringConvertible, Sendable {
        /// The item the resize is made on: the Auto button, the Auto toggle or the spacer.
        let id: String
        /// The units asked for, which may lie far outside the kind's range, even at
        /// Int.min or Int.max.
        let units: Int
        /// The explicit width the resize must write, clamped into the kind's range.
        let expected: ItemWidth

        /// The case as text, so a failing expectation names the item and the units.
        var description: String { "\(id) to \(units) units" }
    }

    /// Seven asks that each leave the kind's range: one unit below the narrow end, 99
    /// units past the wide end, and the two ends of Int. Every one answers the width of
    /// the last unit the kind allows.
    static let clamped: [ClampedCase] = [
        ClampedCase(id: "button", units: 1, expected: .fixed(38)),
        ClampedCase(id: "button", units: 99, expected: .fixed(214)),
        ClampedCase(id: "button", units: Int.max, expected: .fixed(214)),
        ClampedCase(id: "button", units: Int.min, expected: .fixed(38)),
        ClampedCase(id: "spacer", units: 1, expected: .fixed(16)),
        ClampedCase(id: "spacer", units: 99, expected: .fixed(258)),
        ClampedCase(id: "awake", units: 1, expected: .fixed(38))
    ]

    /// A slider's width before a resize, the units asked for, and the flexible width the
    /// resize must give.
    struct SliderCase: CustomStringConvertible, Sendable {
        /// The width the slider holds now, which a hand-edited config may have set.
        let current: ItemWidth
        /// The units the resize asks for.
        let units: Int
        /// The flexible width the item must end with.
        let expected: ItemWidth

        /// The case as text, so a failing expectation names the width and the units.
        var description: String { "\(current) to \(units) units" }
    }

    /// Two slider resizes: one keeps a 150 point minimum, which fits under the 258 points
    /// of 12 units, and one lowers a 200 point minimum, which does not fit under the 126
    /// points of 6 units.
    static let sliderWidths: [SliderCase] = [
        SliderCase(
            current: .flexible(minimum: 150, preferred: 240), units: 12,
            expected: .flexible(minimum: 150, preferred: 258)),
        SliderCase(
            current: .flexible(minimum: 200, preferred: 300), units: 6,
            expected: .flexible(minimum: 126, preferred: 126))
    ]

    /// A hand-set width that is not a whole number of grid units, on a bar with little room: the items of
    /// the function-key group, the id whose width is off the grid, the bar width, how many items the bar
    /// drops at that width, and the units a drag must stop at.
    struct OffGridCase: CustomStringConvertible, Sendable {
        /// The items of the function-key group, in bar order.
        let items: [BarItem]
        /// The id of the item whose width is off the grid.
        let id: String
        /// The bar width the fit checks use.
        let barWidth: CGFloat
        /// How many items the bar drops before any edit.
        let dropped: Int
        /// The units a drag must stop at: the widest grid width that is no wider than the width the item
        /// has now, which for 75 points is 3 units, 60 points, and not the 4 units that width rounds to.
        let stopUnits: Int

        /// The case as text, so a failing expectation names the item and the bar width.
        var description: String { "\(id) on a \(barWidth) point bar" }
    }

    /// Two off-grid widths, both at 75 points, whose nearest unit is 4 units, 82 points, which is wider
    /// than the width the item has. On the 400 point bar the five buttons a to e, with "d" at 75, take
    /// 521 points once the 5 gaps, the 148 point group switch and the 28 points of the insets are counted,
    /// so the bar draws a, b and c and drops d and e. On the 390 point bar the three buttons a, b and c,
    /// with "a" at 75, take 389 points, so all three are drawn and 1 point is spare. Both stop at 3 units,
    /// 60 points, since 4 units are 82 points and need room neither bar has.
    static let offGridWidths: [OffGridCase] = [
        OffGridCase(
            items: [
                EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
                EditFixtures.button("c", width: 60), EditFixtures.button("d", width: 75),
                EditFixtures.button("e", width: 60)
            ],
            id: "d", barWidth: 400, dropped: 2, stopUnits: 3),
        OffGridCase(
            items: [
                EditFixtures.button("a", width: 75), EditFixtures.button("b", width: 60),
                EditFixtures.button("c", width: 60)
            ],
            id: "a", barWidth: 390, dropped: 0, stopUnits: 3)
    ]

    /// Input: a 1200 point bar whose function-key group holds an Auto button, a 40 point
    /// button, a hand-set 300 point button, an Auto slider and an Auto spacer. Expected:
    /// 3, 2, 14, 11 and 1 units. Why: the units are the item's preferred width read back
    /// on the 22 point grid, so a hand-set width answers the units it really is, which is
    /// what a drag reads on its first move, even for a width outside the kind's range.
    @Test("the units of an item are the units of its preferred width")
    func widthUnitsRoundsThePreferredWidth() throws {
        let config = EditFixtures.config(
            functionKeys: [
                autoButton("auto"), EditFixtures.button("narrow", width: 40),
                EditFixtures.button("hand", width: 300),
                BarItem(id: "vol", kind: .slider(.outputVolume)), EditFixtures.spacer("gap")
            ])
        let session = try EditFixtures.session(config, width: 1200)
        #expect(session.widthUnits(of: "auto") == 3)
        #expect(session.widthUnits(of: "narrow") == 2)
        #expect(session.widthUnits(of: "hand") == 14)
        #expect(session.widthUnits(of: "vol") == 11)
        #expect(session.widthUnits(of: "gap") == 1)
    }

    /// Input: the defaults on a 1200 point bar with function-keys shown, and the ids
    /// "zzz", "group-switch" and "pin", which no group holds, and "play", which the
    /// media-keys group holds. Expected: nil units and no maximum for all four. Why: both
    /// answers describe the item of the shown group only, so an id of another group has
    /// neither, and the ids the bar draws itself are not items of a group at all.
    @Test("an id that is not on the shown group has no units and no maximum")
    func unknownIDHasNoUnitsAndNoMaximum() throws {
        let session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        // "play" is an item, but of the media-keys group, which the bar does not show now.
        for id in ["zzz", "group-switch", "pin", "play"] {
            #expect(session.widthUnits(of: id) == nil)
            #expect(session.maxUnits(for: id) == nil)
        }
    }

    /// Input: a 1200 point bar whose function-key group holds one item of each kind, an
    /// Auto button, an Auto keep-awake toggle, an Auto slider and an Auto spacer, beside a
    /// hand-set 300 point button. Expected: 10, 10, 20 and 12 units, the tops of the four
    /// ranges, and 14 for the 300 point button. Why: a bar with room lets an item grow to
    /// the top of its kind's range, and an item wider than its own range keeps at least
    /// the units it has now.
    @Test("the maximum units are the top of the kind's range on a bar with room")
    func maxUnitsIsTheTopOfTheRangeOnARoomyBar() throws {
        let config = EditFixtures.config(
            functionKeys: [
                autoButton("button"), BarItem(id: "awake", kind: .toggle(.keepDisplayAwake)),
                BarItem(id: "vol", kind: .slider(.outputVolume)), EditFixtures.spacer("gap"),
                EditFixtures.button("hand", width: 300)
            ])
        let session = try EditFixtures.session(config, width: 1200)
        #expect(session.maxUnits(for: "button") == 10)
        #expect(session.maxUnits(for: "awake") == 10)
        #expect(session.maxUnits(for: "vol") == 20)
        #expect(session.maxUnits(for: "gap") == 12)
        #expect(session.maxUnits(for: "hand") == 14)
    }

    /// Input: two 60 point buttons a and b on a 348 point bar, where the two need 308
    /// points and 40 are spare; "a" is widened to 4 units and then to 5. Expected: a
    /// maximum of 4 units for both items, the 4 unit resize applied with .fixed(82)
    /// written, and the 5 unit resize refused with barFull, leaving the draft the first
    /// resize had made. Arithmetic: 4 units are 82 points and take 330 points in all,
    /// while 5 units are 104 and would take 352, more than the bar has, so "b" would be
    /// dropped. Why: an item may not grow into the room of an item that is drawn.
    @Test("the maximum units can be reached, and one unit more is refused")
    func wideningToMaxUnitsIsAppliedAndOneMoreIsRefused() throws {
        var session = try twoButtonSession(width: 348)
        #expect(session.maxUnits(for: "a") == 4)
        #expect(session.maxUnits(for: "b") == 4)
        #expect(session.resize("a", units: 4) == .applied)
        #expect(try shown("a", in: session).explicitWidth == .fixed(82))
        let afterFirst = session
        #expect(session.resize("a", units: 5) == .refused(.barFull))
        #expect(session == afterFirst)
    }

    /// Input: three 60 point buttons a, b and c on a 400 point bar, all three drawn, and
    /// "a" widened to each of 2 to 10 units on a fresh copy of the session. Expected:
    /// applied up to 4 units and refused with barFull above that, and a maximum of 4
    /// units. Arithmetic: the three take 374 of the 400 points, so 26 are spare, and
    /// every unit above 3 takes 22 more, which leaves room for exactly one more unit. Why:
    /// the maximum is the last width the bar has room for, and one unit past it is
    /// refused rather than allowed to drop an item.
    @Test("a resize is refused exactly above the maximum units", arguments: Array(2...10))
    func resizeIsRefusedExactlyAbovePerMaxUnits(_ units: Int) throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60),
                EditFixtures.button("c", width: 60)
            ])
        let session = try EditFixtures.session(config, width: 400)
        #expect(session.maxUnits(for: "a") == 4)
        let expected: EditOutcome = units <= 4 ? .applied : .refused(.barFull)
        var copy = session
        #expect(copy.resize("a", units: units) == expected)
    }

    /// Input: two groups holding two 60 point buttons a and b, and "a" widened to 4 units,
    /// which takes 374 points once the 38 point pin is counted; the same widening on a
    /// 373 point bar with the pin, on a 374 point bar with the pin, and on a 373 point bar
    /// with no pin. Expected: refused with barFull at 373, applied at 374, applied with no
    /// pin at 373, and a maximum of 3 units at 373 with the pin and of 4 at 374. Why: the
    /// pin is counted in every fit check exactly where the bar draws it, a bar of two or
    /// more groups, so it takes room from the items.
    @Test("the pin is counted in the fit check")
    func thePinIsCountedInTheFitCheck() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60)])
        var tight = try pinned(config, width: 373)
        var roomy = try pinned(config, width: 374)
        var noPin = try EditFixtures.session(config, width: 373)
        #expect(tight.maxUnits(for: "a") == 3)
        #expect(roomy.maxUnits(for: "a") == 4)
        #expect(tight.resize("a", units: 4) == .refused(.barFull))
        #expect(roomy.resize("a", units: 4) == .applied)
        #expect(noPin.resize("a", units: 4) == .applied)
    }

    /// Input: two 60 point buttons a and b, and "a" widened to 4 units, which takes 330
    /// points once the 148 point group switch is counted; the same widening on a 329 point
    /// bar, on a 330 point bar, and in a config of one group only on a 329 point bar.
    /// Expected: refused with barFull at 329, applied at 330, and applied with one group,
    /// where the row needs 176 points and no switch is drawn. Why: the group switch is
    /// counted in every fit check of a config with two or more groups, and nowhere in a
    /// config with one group.
    @Test("the group switch is counted in the fit check")
    func theGroupSwitchIsCountedInTheFitCheck() throws {
        let buttons = [EditFixtures.button("a", width: 60), EditFixtures.button("b", width: 60)]
        var tight = try EditFixtures.session(EditFixtures.config(functionKeys: buttons), width: 329)
        var roomy = try EditFixtures.session(EditFixtures.config(functionKeys: buttons), width: 330)
        let oneGroup = ConfigDocument(
            groups: [BarGroup(id: PrebuiltGroups.functionKeys.id, name: "Function Keys", items: buttons)])
        var alone = try EditFixtures.session(oneGroup, width: 329)
        #expect(tight.resize("a", units: 4) == .refused(.barFull))
        #expect(roomy.resize("a", units: 4) == .applied)
        #expect(alone.droppedCount == 0)
        #expect(alone.resize("a", units: 4) == .applied)
    }

    /// Input: five 60 point buttons a to e on a 400 point bar, where the bar draws a, b and
    /// c and drops d and e; "a" is narrowed to 2 units, the dropped "d" is narrowed to 2
    /// units, and the dropped "e" is widened to the 3 units it already has. Expected: all
    /// three applied, "a" ending at .fixed(38), "d" free to stay dropped, and "e" carrying
    /// the explicit .fixed(60) it asked for, with the items still in order. Why: a width
    /// that is not wider can never hide anything, so a resize is never refused for width
    /// when the item shrinks or keeps its width, even on a bar that is already overfull.
    @Test("narrowing on an overfull bar is never refused")
    func narrowingOnAnOverfullBarIsNeverRefused() throws {
        var session = try overfullSession()
        #expect(session.droppedCount == 2)
        #expect(session.resize("a", units: 2) == .applied)
        #expect(try shown("a", in: session).explicitWidth == .fixed(38))
        #expect(session.resize("d", units: 2) == .applied)
        #expect(session.resize("e", units: 3) == .applied)
        #expect(try shown("e", in: session).explicitWidth == .fixed(60))
        #expect(session.items.map(\.id) == ["a", "b", "c", "d", "e"])
    }

    /// Input: the five buttons of the 400 point bar above, with the dropped "d" widened to
    /// 4 units. Expected: refused with barFull, the session exactly as it was, and a
    /// maximum of 3 units, the width "d" has now. Why: an item the bar does not draw may
    /// not grow, because growing it takes room from the items that are drawn and would
    /// hide one, so the width it has today is the widest it may be.
    @Test("widening a dropped item is refused")
    func wideningADroppedItemIsRefused() throws {
        let before = try overfullSession()
        var session = before
        #expect(session.maxUnits(for: "d") == 3)
        #expect(session.resize("d", units: 4) == .refused(.barFull))
        #expect(session == before)
    }

    /// Input: the five buttons of the 400 point bar above, with the drawn "a" widened to 4
    /// units, and the same widening to 5 units on a fresh session. Expected: a maximum of
    /// 4 units, the 4 unit resize applied, leaving 368 points of the 372 the bar has
    /// between its insets, and the 5 unit resize refused with barFull and leaving both the
    /// items and the draft as they were. Why: a wider item is only allowed when no drawn
    /// item is hidden, and 5 units would take 390 points and drop "c".
    @Test("a widening that would hide a drawn item is refused and the draft is kept")
    func wideningThatWouldHideADrawnItemIsRefusedAndTheDraftIsKept() throws {
        let before = try overfullSession()
        var widened = before
        #expect(widened.maxUnits(for: "a") == 4)
        #expect(widened.resize("a", units: 4) == .applied)
        #expect(try shown("a", in: widened).explicitWidth == .fixed(82))
        var tooWide = before
        #expect(tooWide.resize("a", units: 5) == .refused(.barFull))
        #expect(tooWide.items == before.items)
        #expect(!tooWide.isDirty)
    }

    /// Input: a 38 point button "a" and a 60 point button "b" on a 300 point bar; "a" is
    /// set to Auto, and the same edit is made on a 308 point bar. Expected: refused with
    /// barFull at 300, with "a" still .fixed(38), and applied at 308 with a nil explicit
    /// width. Why: Auto is 60 points, wider than the 38 points "a" has, so at 300 the Auto
    /// width would drop "b", while at 308 the two buttons fit exactly and the Auto width
    /// is written.
    @Test("an Auto width that widens past the room is refused")
    func autoThatWidensPastTheRoomIsRefused() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a", width: 38), EditFixtures.button("b", width: 60)])
        var tight = try EditFixtures.session(config, width: 300)
        var roomy = try EditFixtures.session(config, width: 308)
        #expect(tight.resize("a", units: nil) == .refused(.barFull))
        #expect(try shown("a", in: tight).explicitWidth == .fixed(38))
        #expect(roomy.resize("a", units: nil) == .applied)
        #expect(try shown("a", in: roomy).explicitWidth == nil)
    }

    /// Input: an Auto button "a" and a 214 point button "wide" on a 1200 point bar, both
    /// set to Auto. Expected: the Auto button's edit applied with the draft clean and the
    /// items unchanged, and the 214 point button's edit applied, clearing its explicit
    /// width. Why: setting Auto on an item that is already Auto writes back the width it
    /// has, so nothing changes and the draft stays clean, while a narrower width is never
    /// refused.
    @Test("setting Auto on an Auto item changes nothing")
    func autoOfAnAutoItemChangesNothing() throws {
        let config = EditFixtures.config(
            functionKeys: [autoButton("a"), EditFixtures.button("wide", width: 214)])
        var session = try EditFixtures.session(config, width: 1200)
        let before = session.items
        #expect(session.resize("a", units: nil) == .applied)
        #expect(!session.isDirty)
        #expect(session.items == before)
        #expect(session.resize("wide", units: nil) == .applied)
        #expect(try shown("wide", in: session).explicitWidth == nil)
    }

    /// Input: an Auto button on a 1200 point bar, resized to 3 units and then back to Auto.
    /// Expected: the 3 unit resize applied and writing the explicit .fixed(60), which makes
    /// the draft dirty, and the Auto resize returning the draft to the config it started
    /// from, clean. Why: a number always writes an explicit width, even when that width is
    /// the one the item already had, so the draft is dirty, and only a nil width takes the
    /// key back out.
    @Test("a number always writes an explicit width")
    func aNumberAlwaysWritesAnExplicitWidth() throws {
        let config = EditFixtures.config(functionKeys: [autoButton("a")])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.resize("a", units: 3) == .applied)
        #expect(try shown("a", in: session).explicitWidth == .fixed(60))
        #expect(session.isDirty)
        #expect(session.resize("a", units: nil) == .applied)
        #expect(session.resultingConfig == config)
        #expect(!session.isDirty)
    }

    /// Input: a 60 point button on a 1200 point bar, resized to 4 units and then back to 3.
    /// Expected: the draft dirty after the first resize, and after the second equal to the
    /// config the session started from, so clean again. Why: an explicit width written
    /// back to the width the item had gives a document equal to the original, and a clean
    /// draft writes nothing at all.
    @Test("resizing back equals the original for an explicit item")
    func resizingBackEqualsTheOriginalForAnExplicitItem() throws {
        let config = EditFixtures.config(functionKeys: [EditFixtures.button("a", width: 60)])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.resize("a", units: 4) == .applied)
        #expect(session.isDirty)
        #expect(session.resize("a", units: 3) == .applied)
        #expect(session.resultingConfig == config)
        #expect(!session.isDirty)
    }

    /// Input: a 1200 point bar whose function-key group holds an Auto button, an Auto
    /// keep-awake toggle and an Auto spacer, with one item of the case resized. Expected:
    /// the fixed width of the case, applied every time. Why: a resize clamps the units
    /// into the kind's range before it writes them, so an ask past an end of the range
    /// writes the width of the last unit the kind allows, and Int.min or Int.max cannot
    /// trap on the way there.
    @Test("units are clamped into the kind's range", arguments: EditSessionResizeTests.clamped)
    func unitsAreClampedIntoTheKindsRange(_ asked: ClampedCase) throws {
        let config = EditFixtures.config(
            functionKeys: [
                autoButton("button"), BarItem(id: "awake", kind: .toggle(.keepDisplayAwake)),
                EditFixtures.spacer("spacer")
            ])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.resize(asked.id, units: asked.units) == .applied)
        #expect(try shown(asked.id, in: session).explicitWidth == asked.expected)
    }

    /// Input: the defaults on a 1200 point bar with function-keys shown, and a resize of
    /// "zzz", "group-switch", "pin" and of "play", an item of the media-keys group.
    /// Expected: all four refused with unknownItem, and the session exactly what it was.
    /// Why: only an item of the shown group can be resized, and the ids the bar draws
    /// itself are not items of a group, so there is nothing to resize.
    @Test("an unknown id is refused and the draft is kept")
    func anUnknownIDIsRefusedAndTheDraftIsKept() throws {
        let before = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        var session = before
        for id in ["zzz", "group-switch", "pin", "play"] {
            #expect(session.resize(id, units: 4) == .refused(.unknownItem))
        }
        #expect(session == before)
    }

    /// Input: both groups holding an item "a" at 60 points, unused holding one 100 point
    /// button, media-keys shown, and its "a" widened to 4 units. Expected: the media-keys
    /// "a" is .fixed(82), the function-keys "a" is still .fixed(60) and unused is
    /// unchanged. Why: a resize edits the item of the shown group only, and it never
    /// touches `unused`.
    @Test("only the shown group's item changes")
    func onlyTheShownGroupsItemChanges() throws {
        let config = EditFixtures.config(
            functionKeys: [EditFixtures.button("a", width: 60)],
            controls: [EditFixtures.button("a", width: 60)],
            unused: [EditFixtures.button("kept")])
        var session = try EditFixtures.session(config, width: 400)
        #expect(session.show(PrebuiltGroups.mediaKeys.id) == .applied)
        #expect(session.resize("a", units: 4) == .applied)
        let widened = try item("a", in: PrebuiltGroups.mediaKeys.id, of: session.resultingConfig)
        let untouched = try item("a", in: PrebuiltGroups.functionKeys.id, of: session.resultingConfig)
        #expect(widened.explicitWidth == .fixed(82))
        #expect(untouched.explicitWidth == .fixed(60))
        #expect(session.resultingConfig.unused == config.unused)
    }

    /// Input: two Auto buttons a and b on a 1200 point bar; "a" is widened to 4 units, the
    /// draft is encoded and read back, and "a" is then set to Auto again. Expected: the
    /// bytes hold a width and read back as the same document with "a" at .fixed(82), and
    /// once "a" is Auto the bytes hold no width at all and read back equal to the draft.
    /// Why: a file holds a width in points, and the width key is written only for an
    /// explicit width, so setting Auto takes the key back out of the file.
    @Test("the width is saved as points, and Auto removes the key")
    func theWidthIsSavedAsPointsAndAutoRemovesTheKey() throws {
        let config = EditFixtures.config(functionKeys: [autoButton("a"), autoButton("b")])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.resize("a", units: 4) == .applied)
        let written = try session.resultingConfig.encoded()
        #expect(String(decoding: written, as: UTF8.self).contains("width"))
        let result = ConfigParser.parse(written)
        guard case .document(let parsed) = result else {
            Issue.record("the written bytes did not read back as a document: \(result)")
            return
        }
        #expect(parsed == session.resultingConfig)
        let saved = try item("a", in: PrebuiltGroups.functionKeys.id, of: parsed)
        #expect(saved.explicitWidth == .fixed(82))
        #expect(session.resize("a", units: nil) == .applied)
        let auto = try session.resultingConfig.encoded()
        #expect(!String(decoding: auto, as: UTF8.self).contains("width"))
        #expect(ConfigParser.parse(auto) == .document(session.resultingConfig))
    }

    /// Input: the defaults at 1200 points, with the built-in "f5" resized to 3 units and
    /// then removed. Expected: the resize applied with the explicit .fixed(60), the
    /// removal applied, unused empty, and the inventory offering exactly the one prebuilt
    /// F5. Why: this pins today's rule that `EditRules.isBuiltIn` ignores the width, so a
    /// built-in is never kept in unused at any width.
    @Test("a built-in resized and removed is still not kept in unused")
    func aBuiltInResizedAndRemovedIsStillNotKeptInUnused() throws {
        let prebuilt = try #require(PrebuiltGroups.functionKeys.items.first { $0.id == "f5" })
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        #expect(session.resize("f5", units: 3) == .applied)
        #expect(try shown("f5", in: session).explicitWidth == .fixed(60))
        #expect(session.remove("f5") == .applied)
        #expect(session.resultingConfig.unused.isEmpty)
        #expect(session.inventory.filter { $0.id == "f5" } == [prebuilt])
    }

    /// Input: a 60 point button, the volume slider at .flexible(minimum: 120, preferred:
    /// 240) and another 60 point button on a 434 point bar, where the three minimums take
    /// exactly 434 points, and the slider widened to 20 units. Expected: a maximum of 20
    /// units, the resize applied, the explicit width .flexible(minimum: 120, preferred:
    /// 434), and nothing dropped. Why: a slider asks for its preferred width and shrinks
    /// toward its minimum, so widening a slider never takes room from the items beside it,
    /// and its minimum never grows.
    @Test("a slider is never refused when it widens, and keeps its minimum")
    func wideningASliderIsNeverRefusedAndKeepsItsMinimum() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60),
                BarItem(
                    id: "vol", kind: .slider(.outputVolume),
                    width: .flexible(minimum: 120, preferred: 240)),
                EditFixtures.button("b", width: 60)
            ])
        var session = try EditFixtures.session(config, width: 434)
        #expect(session.droppedCount == 0)
        #expect(session.maxUnits(for: "vol") == 20)
        #expect(session.resize("vol", units: 20) == .applied)
        #expect(try shown("vol", in: session).explicitWidth == .flexible(minimum: 120, preferred: 434))
        #expect(session.droppedCount == 0)
    }

    /// Input: a 1200 point bar whose function-key group holds one slider of the case,
    /// resized to the case's units. Expected: the case's flexible width, applied. Why: a
    /// slider's resize writes the units into its preferred width and keeps its minimum
    /// only while that minimum fits under the new width, so a minimum too wide for the
    /// width is lowered to it.
    @Test(
        "a slider keeps its minimum when it widens and lowers it when it narrows",
        arguments: EditSessionResizeTests.sliderWidths)
    func aSliderKeepsACustomMinimumWhenWidenedAndLowersItWhenNarrowed(_ slider: SliderCase) throws {
        let config = EditFixtures.config(
            functionKeys: [BarItem(id: "vol", kind: .slider(.outputVolume), width: slider.current)])
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.resize("vol", units: slider.units) == .applied)
        #expect(try shown("vol", in: session).explicitWidth == slider.expected)
    }

    /// Input: the two 60 point buttons a and b on the 348 point bar of the widening above,
    /// and a widening of "a" to 5 units, which the bar has no room for. Expected: refused
    /// with barFull, the session not dirty, and its document equal to the config the
    /// session started from. Why: a refused edit leaves the draft as it was, so the save
    /// rule still sees nothing to write.
    @Test("a refused resize leaves the session not dirty")
    func aRefusedResizeLeavesTheSessionNotDirty() throws {
        var session = try twoButtonSession(width: 348)
        #expect(session.resize("a", units: 5) == .refused(.barFull))
        #expect(!session.isDirty)
        #expect(session.resultingConfig == session.original)
    }

    /// Input: a 60 point button "a", a slider "vol" held at .flexible(minimum: 50, preferred: 240) and a
    /// 60 point button "b" on a 400 point bar, with "vol" set to Auto. Expected: refused with barFull, the
    /// session exactly as it was and not dirty, "vol" still holding the width the config set, and nothing
    /// dropped. Arithmetic: the three minimums 60 + 50 + 60 are 170, the three gaps are 18, two between the
    /// items and one before the group switch, the group switch is 148 and the two edge insets are 28, which
    /// is 364 points of the 400 the bar has, so `droppedCount` is 0. Auto takes the explicit width out, so
    /// the slider lays out with the default width, whose minimum is 120, and the row then needs 434 points,
    /// more than the bar has, so "b" would be dropped. Why: the layout drops items by their minimum widths,
    /// so an Auto that raises a slider's minimum past the room hides an item the bar draws now, and is
    /// refused even though the preferred width does not grow.
    @Test("an Auto that raises a slider's minimum past the room is refused")
    func autoThatRaisesASlidersMinimumPastTheRoomIsRefused() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60),
                BarItem(
                    id: "vol", kind: .slider(.outputVolume),
                    width: .flexible(minimum: 50, preferred: 240)),
                EditFixtures.button("b", width: 60)
            ])
        let before = try EditFixtures.session(config, width: 400)
        var session = before
        #expect(session.droppedCount == 0, "the three minimums of 170 fit the 400 point bar")
        #expect(session.resize("vol", units: nil) == .refused(.barFull))
        #expect(session == before)
        #expect(!session.isDirty)
        #expect(try shown("vol", in: session).explicitWidth == .flexible(minimum: 50, preferred: 240))
        #expect(session.droppedCount == 0)
    }

    /// Input: the three items above on a 600 point bar, with "vol" set to Auto. Expected: applied, "vol"
    /// Auto with no explicit width, and nothing dropped. Arithmetic: with the Auto minimum of 120 the row
    /// needs 60 + 120 + 60 + 18 + 148 + 28 = 434 points of the 600 the bar has, so the larger minimum hides
    /// nothing. Why: the refusal above is for a bar with no room for the larger minimum, so a bar with room
    /// keeps the Auto it is asked for. This is a guard: it passes before the fix and after it.
    @Test("an Auto that raises a slider's minimum is applied when the bar has room")
    func autoThatRaisesASlidersMinimumIsAppliedWhenTheBarHasRoom() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60),
                BarItem(
                    id: "vol", kind: .slider(.outputVolume),
                    width: .flexible(minimum: 50, preferred: 240)),
                EditFixtures.button("b", width: 60)
            ])
        var session = try EditFixtures.session(config, width: 600)
        #expect(session.droppedCount == 0, "the three minimums of 170 fit the 600 point bar")
        #expect(session.resize("vol", units: nil) == .applied)
        #expect(try shown("vol", in: session).explicitWidth == nil)
        #expect(session.droppedCount == 0)
    }

    /// Input: a 60 point button "a", a slider "vol" held at .flexible(minimum: 120, preferred: 300) and a
    /// 60 point button "b" on a 400 point bar, with "vol" set to Auto. Expected: applied, "vol" Auto at the
    /// default width, and "b" still dropped. Arithmetic: the three minimums 60 + 120 + 60 are 240, plus 18
    /// of gaps, the 148 point group switch and the 28 points of the insets, which is 434 points of the 400
    /// the bar has, so one item is dropped. Auto asks for .flexible(minimum: 120, preferred: 240), whose
    /// minimum is the one "vol" already has and whose preferred is narrower than the 300 it has. Why: a
    /// width that is not wider than the width the item has can hide nothing, so an Auto is never refused on
    /// a bar that is already overfull. This is a guard: it passes before the fix and after it.
    @Test("an Auto that does not raise the minimum stays allowed on an overfull bar")
    func autoThatDoesNotRaiseTheMinimumStaysAllowedOnAnOverfullBar() throws {
        let config = EditFixtures.config(
            functionKeys: [
                EditFixtures.button("a", width: 60),
                BarItem(
                    id: "vol", kind: .slider(.outputVolume),
                    width: .flexible(minimum: 120, preferred: 300)),
                EditFixtures.button("b", width: 60)
            ])
        var session = try EditFixtures.session(config, width: 400)
        #expect(session.droppedCount == 1, "the three minimums take 434 points of the 400 the bar has")
        #expect(session.resize("vol", units: nil) == .applied)
        #expect(try shown("vol", in: session).explicitWidth == nil)
        #expect(try shown("vol", in: session).width == .flexible(minimum: 120, preferred: 240))
        #expect(session.droppedCount == 1)
    }

    /// Input: the two cases above, each read with `maxUnits(for:)` and then resized to the units that
    /// answered, on a copy of the session. Expected: 3 units both times, the same items dropped as before
    /// the read, and the resize applied. Why: the floor of `maxUnits` reads the units of the item's
    /// preferred width, which rounds, so a hand-set 75 points answers 4 units, 82 points, while `resize`
    /// writes 82 points, wider than the item has, and is refused with barFull, which would leave a drag
    /// stopped at a width the item cannot take. The stop point is the largest grid width that is no
    /// wider than the width the item has, so the answer must be units a resize accepts.
    @Test(
        "the units a drag stops at are units a resize accepts",
        arguments: EditSessionResizeTests.offGridWidths)
    func maxUnitsNeverAnswersUnitsResizeRefuses(_ testCase: OffGridCase) throws {
        let session = try EditFixtures.session(
            EditFixtures.config(functionKeys: testCase.items), width: testCase.barWidth)
        #expect(session.droppedCount == testCase.dropped, "the bar drops what it drops before the read")
        let maxUnits = try #require(
            session.maxUnits(for: testCase.id), "the shown group holds no item '\(testCase.id)'")
        #expect(maxUnits == testCase.stopUnits, "the drag stops at the units the bar has room for")
        var copy = session
        #expect(copy.resize(testCase.id, units: maxUnits) == .applied, "the stop point is never refused")
    }

    /// Input: the five buttons of the overfull 400 point bar above, with "d" at 60 points, which is exactly
    /// the 3 grid units 60 points are, read with `maxUnits(for: "d")` and then resized to the units that
    /// answered. Expected: a maximum of 3 units and the resize applied. Why: a guard: an item whose width is
    /// a whole number of units answers its own units when no wider width fits, and those units write back the
    /// width the item has, which no bar refuses, so a drag's stop point is a width the item can take.
    @Test("an on-grid item keeps answering its own units when the bar has no room to widen it")
    func anOnGridItemKeepsAnsweringItsOwnUnitsWhenTheBarHasNoRoom() throws {
        var session = try overfullSession()
        #expect(session.droppedCount == 2)
        #expect(session.maxUnits(for: "d") == 3)
        #expect(session.resize("d", units: 3) == .applied)
    }
}
