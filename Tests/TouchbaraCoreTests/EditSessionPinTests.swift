import CoreGraphics
import Testing

@testable import TouchbaraCore

/// A session on the function-key group, made with the pin width `pinWidth`. `nil` is a
/// bar with no pin button, as every session made without the new argument is. The test
/// fails, and does not crash, when the session cannot be made.
///
/// - Parameters:
///   - config: the document the draft starts from.
///   - width: the bar width the fit checks use.
///   - pinWidth: the pin width to hold, or nil for a bar with no pin.
private func pinnedSession(
    _ config: ConfigDocument, width: CGFloat, pinWidth: CGFloat?
) throws -> EditSession {
    let session = EditSession(
        config: config, layer: PrebuiltGroups.functionKeys.id, barWidth: width, pinWidth: pinWidth)
    return try #require(session, "the config has no function-key group")
}

/// The edit session checks every fit against the bar width it holds. The pin button,
/// which sits left of the group switch, is counted wherever the switch is drawn: a bar
/// of two or more groups. A session made without the new `pinWidth` argument holds none,
/// so it behaves exactly as it did before the pin.
@Suite("The edit session with a pin")
struct EditSessionPinTests {
    /// Input: the default config, two groups, on a 1078 point bar, made once with no
    /// pin width and once with `ItemDefaults.pinWidth`. Expected: the first session
    /// reports `pinWidth` nil and the second reports 38 points, which is
    /// `WidthUnits.width(units: 2)`. Why: a session keeps the pin width it was made
    /// with, and a session made without the argument has none.
    @Test("a session made without a pin width holds nil, and one with it holds 38 points")
    func sessionKeepsItsPinWidth() throws {
        let width: CGFloat = 1078
        let plain = try EditFixtures.session(ConfigDocument.defaults, width: width)
        #expect(plain.pinWidth == nil)
        let pinned = try pinnedSession(
            ConfigDocument.defaults, width: width, pinWidth: ItemDefaults.pinWidth)
        #expect(pinned.pinWidth == ItemDefaults.pinWidth)
        #expect(pinned.pinWidth == 38)
    }

    /// Input: the prebuilt function-key row, 13 buttons of 60 points, in a 1078 point
    /// bar with two groups, and a 38 point button "n" inserted at index 0. Expected:
    /// without a pin width the insert applies and leads the items, and with
    /// `ItemDefaults.pinWidth` the same insert is refused with `.barFull` and the items
    /// stay the prebuilt row. Arithmetic: the room is 1078 - 28 = 1050 and the row is
    /// 780 + 78 + 148 = 1006, so 44 points are free, and the insert with its gap needs
    /// 38 + 6 = 44, which is exactly what is free. The pin takes 38 + 6 = 44 points too,
    /// so the row with the insert needs 1094 and would drop a button. Why: the pin
    /// counts in every fit check of the session, exactly where the switch is drawn.
    /// The width is the width the row fills exactly with a switch, 1034, plus the pin
    /// and its gap: 1034 + 38 + 6 = 1078.
    @Test("an insert a switch alone has room for is refused once a pin is counted")
    func insertFitsWithoutAPinAndIsRefusedWithOne() throws {
        let width: CGFloat = 1078
        var withoutPin = try EditFixtures.session(ConfigDocument.defaults, width: width)
        #expect(withoutPin.insert(EditFixtures.button("n", width: 38), at: 0) == .applied)
        #expect(withoutPin.items.first?.id == "n")
        var pinned = try pinnedSession(
            ConfigDocument.defaults, width: width, pinWidth: ItemDefaults.pinWidth)
        #expect(pinned.insert(EditFixtures.button("n", width: 38), at: 0) == .refused(.barFull))
        #expect(pinned.items == PrebuiltGroups.functionKeys.items)
    }

    /// Input: one group only, `ConfigDocument(groups: [PrebuiltGroups.functionKeys])`,
    /// the prebuilt row of 13 buttons of 60 points, in a 902 point bar, with
    /// `ItemDefaults.pinWidth`. Expected: a 16 point button at index 0 applies, and a
    /// 17 point button at index 0 is refused with `.barFull` and leaves the items alone.
    /// Arithmetic: with one group there is no switch and no pin, so the room is
    /// 902 - 28 = 874 and the row is 780 + 72 = 852. A 16 point button with its 6 point
    /// gap takes it to 874 exactly, and 17 points need one point more. Why: a bar with
    /// one group draws neither the switch nor the pin, so neither is counted.
    @Test("with one group no pin is drawn, so the fit checks do not count it")
    func oneGroupDrawsNoPin() throws {
        let oneGroup = ConfigDocument(groups: [PrebuiltGroups.functionKeys])
        var room = try pinnedSession(oneGroup, width: 902, pinWidth: ItemDefaults.pinWidth)
        #expect(room.insert(EditFixtures.button("n", width: 16), at: 0) == .applied)
        var tight = try pinnedSession(oneGroup, width: 902, pinWidth: ItemDefaults.pinWidth)
        #expect(tight.insert(EditFixtures.button("n", width: 17), at: 0) == .refused(.barFull))
        #expect(tight.items == PrebuiltGroups.functionKeys.items)
    }

    /// Input: the prebuilt function-key row, 13 buttons of 60 points, in a 1078 point
    /// bar with two groups and the 38 point pin. Expected: 13 items, still the prebuilt
    /// row, and a drop index of 0 at x 0, 12 at x 836 (the middle of the last button)
    /// and 13 at x 900, which is inside the pin. Arithmetic: 15 placed things take 14
    /// gaps of 6, 84 in all, so 780 + 84 + 38 + 148 = 1050 = 1078 - 28, and the row
    /// fills the bar exactly with both the pin and the switch placed. The last button
    /// sits at 14 + 12 * 66 = 806, with its middle at 836, and the pin is at
    /// 1078 - 14 - 192 = 872. Why: neither the pin nor the switch has an index among
    /// the items, so a drop index never counts them.
    @Test("nothing is dropped at the exact pinned width, and dropIndex skips the pin")
    func nothingDropsAtTheExactPinnedWidth() throws {
        let pinned = try pinnedSession(
            ConfigDocument.defaults, width: 1078, pinWidth: ItemDefaults.pinWidth)
        #expect(pinned.items.count == 13)
        #expect(pinned.items == PrebuiltGroups.functionKeys.items)
        #expect(pinned.dropIndex(atX: 0) == 0)
        #expect(pinned.dropIndex(atX: 836) == 12)
        #expect(pinned.dropIndex(atX: 900) == 13)
    }
}
