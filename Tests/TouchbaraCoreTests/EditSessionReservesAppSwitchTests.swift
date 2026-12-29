import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The bar width at which the function-key row fills a bar that counts the group switch and the pin.
/// The row is esc and F1 to F12, 13 buttons of 60 points. With the 148 point group switch, the 38 point
/// pin and 14 gaps of 6 between the 15 placed things, the row takes 780 + 84 + 38 + 148 = 1050, and the
/// two 14 point insets add 28, which is 1078.
private let exactFitWithSwitchAndPin: CGFloat = 1078

/// The bar width at which the same row fills a bar that counts the group switch alone:
/// 780 + 78 + 148 + 28 = 1034, with 13 gaps between the 14 placed things.
private let exactFitWithSwitchOnly: CGFloat = 1034

/// The config of one group, the function-key row. A bar of one group draws neither the group switch nor the
/// pin, unless the session is told that an app view is in front.
private func oneGroupConfig() -> ConfigDocument {
    ConfigDocument(groups: [PrebuiltGroups.functionKeys])
}

/// A session on the function-key group of `config`, with the bar width `width`, the pin width `pinWidth` and
/// the flag `reservesAppSwitch`. The test fails, and does not crash, when the session cannot be made.
private func makeSession(
    _ config: ConfigDocument, width: CGFloat, pinWidth: CGFloat? = ItemDefaults.pinWidth,
    reservesAppSwitch: Bool
) throws -> EditSession {
    let session = EditSession(
        config: config, layer: PrebuiltGroups.functionKeys.id, barWidth: width, pinWidth: pinWidth,
        reservesAppSwitch: reservesAppSwitch)
    return try #require(session, "the config has no function-key group")
}

/// An edit session with an app view in front reserves the group switch and the pin even on a bar of one
/// group, since the live bar draws both then. The flag `reservesAppSwitch` defaults to false, so a session
/// made without it counts neither, as it did before.
@Suite("The edit session that reserves the app switch")
struct EditSessionReservesAppSwitchTests {
    /// Input: one group, the flag on, the pin width, a 1078 point bar. Expected: the session draws the group
    /// switch. Why: with an app view in front the live bar draws the switch, so the Edit Bar reserves it even
    /// with one group.
    @Test("one group with the flag draws the group switch")
    func oneGroupWithTheFlagDrawsTheGroupSwitch() throws {
        let session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: true)
        #expect(session.drawsGroupSwitch)
    }

    /// Input: one group, the flag on, no pin, a 1034 point bar and then a 1033 point bar. Expected: nothing is
    /// dropped at 1034 and one button is dropped at 1033. Arithmetic: 13 buttons of 60, 13 gaps of 6 and the
    /// switch take 1006, and the insets add 28. Why: the switch is counted in every fit check, so a bar one
    /// point short of it drops the last button.
    @Test("the switch is counted, and one point short of it drops a button")
    func theSwitchIsCountedWithoutAPin() throws {
        let exact = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchOnly, pinWidth: nil, reservesAppSwitch: true)
        #expect(exact.droppedCount == 0)
        let short = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchOnly - 1, pinWidth: nil, reservesAppSwitch: true)
        #expect(short.droppedCount == 1)
    }

    /// Input: one group, the flag on, the pin width 38, a 1078 point bar and then a 1077 point bar. Expected:
    /// nothing is dropped at 1078, where the row, the pin and the switch fill the bar exactly, and one button
    /// is dropped at 1077. Arithmetic: 780 + 84 + 38 + 148 = 1050, and the insets add 28. Why: the pin is
    /// counted beside the switch wherever the switch is drawn, so one point short of the exact fit drops a
    /// button.
    @Test("the pin is counted beside the switch, so one point short of the exact fit drops a button")
    func thePinIsCountedBesideTheSwitch() throws {
        let exact = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: true)
        #expect(exact.droppedCount == 0)
        #expect(exact.items == PrebuiltGroups.functionKeys.items)
        let short = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: true)
        #expect(short.droppedCount == 1)
    }

    /// Input: one group, the flag on, a 1078 point bar, and a 16 point button inserted at index 0, once with
    /// the pin and once without it. Expected: with the pin the insert is refused with `.barFull` and the items
    /// stay the prebuilt row, and without the pin it applies and leads the items. Arithmetic: with the pin the
    /// 14 items take 796, and the switch, the pin and 15 gaps take 276, which is 1072 against the room of
    /// 1050, so the last button drops. Without the pin the same items take 1028. Why: `fits` refuses an edit
    /// that hides a button the bar draws now, and the pin decides it.
    @Test("an insert the full bar has no room for is refused once the pin is counted")
    func fitsRefusesAnInsertOnlyWhenThePinIsCounted() throws {
        var pinned = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: true)
        #expect(pinned.insert(EditFixtures.button("n", width: 16), at: 0) == .refused(.barFull))
        #expect(pinned.items == PrebuiltGroups.functionKeys.items)
        var unpinned = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, pinWidth: nil, reservesAppSwitch: true)
        #expect(unpinned.insert(EditFixtures.button("n", width: 16), at: 0) == .applied)
        #expect(unpinned.items.first?.id == "n")
    }

    /// Input: one group, the flag on, a 1078 point bar, and `maxUnits` for F1, which holds 3 units of 60
    /// points. Expected: 3. Why: a 4 unit F1 is 82 points, and with it the last button drops, so the widest F1
    /// the bar has room for is 3. Without the flag the answer is 10 (see
    /// `theFlagOffKeepsMaxUnitsAndFitsAsTheyWere`).
    @Test("maxUnits stops at the room the reserved block leaves")
    func maxUnitsStopsAtTheRoomTheReservedBlockLeaves() throws {
        let session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: true)
        #expect(session.maxUnits(for: "f1") == 3)
    }

    /// Input: one group, no flag, the pin width 38, a 1033 point bar and a 1077 point bar. Expected: no switch
    /// is drawn and nothing is dropped at either width. Arithmetic: with no switch and no pin the row takes
    /// 780 + 72 = 852, which is under the room of 1005 at 1033. Why: without the flag a bar of one group draws
    /// neither the switch nor the pin, so the session keeps the fit it had before the flag.
    @Test("without the flag one group draws no switch and counts no pin")
    func theFlagOffDrawsNoSwitchAndCountsNoPin() throws {
        let narrow = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchOnly - 1, reservesAppSwitch: false)
        #expect(!narrow.drawsGroupSwitch)
        #expect(narrow.droppedCount == 0)
        let wide = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: false)
        #expect(wide.droppedCount == 0)
    }

    /// Input: one group, the pin width 38 and a 1078 point bar, made once without the flag and once with it
    /// set to false. Expected: the two sessions are equal. Why: the flag defaults to false, so a session made
    /// without it is the session the code made before the flag existed.
    @Test("a session made without the flag equals one made with it set to false")
    func aSessionMadeWithoutTheFlagIsOneMadeWithItFalse() throws {
        let plain = try #require(
            EditSession(
                config: oneGroupConfig(), layer: PrebuiltGroups.functionKeys.id,
                barWidth: exactFitWithSwitchAndPin, pinWidth: ItemDefaults.pinWidth),
            "the config has no function-key group")
        let explicit = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: false)
        #expect(plain == explicit)
    }

    /// Input: one group, no flag, the pin width 38 and a 1078 point bar. Expected: `maxUnits` for F1 is 10,
    /// the top of its range, and a 16 point insert at index 0 applies. Arithmetic: with no switch and no pin
    /// the row takes 1006 with the widest F1 of 214 points, under the room of 1050, and the insert takes 874.
    /// Why: without the flag nothing is reserved, so the bar that refuses an insert with the switch and the
    /// pin still takes it.
    @Test("without the flag maxUnits and fits are what they were")
    func theFlagOffKeepsMaxUnitsAndFitsAsTheyWere() throws {
        var session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin, reservesAppSwitch: false)
        #expect(session.maxUnits(for: "f1") == 10)
        #expect(session.insert(EditFixtures.button("n", width: 16), at: 0) == .applied)
    }

    /// Input: the two prebuilt groups, a session on the function keys with the pin width 38 and a 1077 point
    /// bar, once with the flag off and once on. Expected: both draw the switch and both drop one button. Why:
    /// with two groups the bar already draws the switch, so the flag adds no second switch and changes no count.
    @Test("with two groups the flag adds no second switch")
    func twoGroupsCountOneSwitchWithOrWithoutTheFlag() throws {
        let withoutFlag = try makeSession(
            ConfigDocument.defaults, width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: false)
        let withFlag = try makeSession(
            ConfigDocument.defaults, width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: true)
        #expect(withoutFlag.drawsGroupSwitch)
        #expect(withFlag.drawsGroupSwitch)
        #expect(withoutFlag.droppedCount == 1)
        #expect(withFlag.droppedCount == withoutFlag.droppedCount)
    }

    /// Input: one group, the flag on, a 1077 point bar, so one button drops. Then F12 is removed, which drops
    /// nothing, and the function-key group is reset to its prebuilt row. Expected: the reset applies, the row
    /// is back, the switch is still drawn and one button drops again. Why: a reset writes the group's items
    /// into the session it holds, and the reservation the session was made with must still hold after it.
    @Test("a reset keeps the reserved block")
    func aResetKeepsTheReservedBlock() throws {
        var session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: true)
        #expect(session.droppedCount == 1)
        #expect(session.remove("f12") == .applied)
        #expect(session.droppedCount == 0)
        #expect(session.reset(PrebuiltGroups.functionKeys.id) == .applied)
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.drawsGroupSwitch)
        #expect(session.droppedCount == 1)
    }

    /// Input: one group, the flag on, a 1077 point bar, so one button drops. Then a write of the config owner
    /// lands over the bytes the session started from, a document of the same group with a 52 point bar.
    /// Expected: the rebase returns the bytes of the write, the switch is still drawn and one button still
    /// drops. Why: a rebase replaces the document the session holds, and the reservation the session was made
    /// with must still hold after it.
    @Test("a rebase keeps the reserved block")
    func aRebaseKeepsTheReservedBlock() throws {
        var session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: true)
        let entry = Data("the file when the session started".utf8)
        let written = ConfigDocument(barHeight: 52, groups: [PrebuiltGroups.functionKeys])
        let event = ConfigWriteEvent(
            document: written, data: Data("written bytes".utf8), previousData: entry)
        let returned = session.rebase(onto: event, entryData: entry)
        #expect(returned == event.data)
        #expect(session.original == written)
        #expect(session.drawsGroupSwitch)
        #expect(session.droppedCount == 1)
    }

    /// Input: one group, the flag on, a 1077 point bar, and a copy of the session that the copy takes to 1078
    /// points. Expected: the copy draws the switch, drops nothing and answers 3 units for F1, while the session
    /// it was copied from still drops one button at 1077. Why: the reservation is a setting the session was
    /// made with, so a copy holds it, and the width is the only thing the copy changes.
    @Test("a copy of the session keeps the reserved block")
    func aCopyKeepsTheReservedBlock() throws {
        let session = try makeSession(
            oneGroupConfig(), width: exactFitWithSwitchAndPin - 1, reservesAppSwitch: true)
        var copy = session
        copy.setBarWidth(exactFitWithSwitchAndPin)
        #expect(copy.drawsGroupSwitch)
        #expect(copy.droppedCount == 0)
        #expect(copy.maxUnits(for: "f1") == 3)
        #expect(session.droppedCount == 1)
    }
}
