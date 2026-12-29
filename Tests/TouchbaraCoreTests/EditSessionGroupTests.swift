import Foundation
import Testing

@testable import TouchbaraCore

@Suite(
    "Edit session rules for groups: the implicit switch, indices, switch buttons, reset and the save message")
struct EditSessionGroupTests {
    /// Whether `item` is a switchGroup button.
    static func isSwitch(_ item: BarItem) -> Bool {
        if case .button(.switchGroup) = item.kind {
            return true
        }
        return false
    }

    /// A switchGroup button with the id `to-media` that names the media-keys group.
    static let switchToMedia = BarItem(
        id: "to-media", kind: .button(.switchGroup(GroupID("media-keys")!)), title: "Media",
        symbol: "music.note")

    /// Input: the 13 prebuilt function-key buttons at 1034 points, the width the row fills exactly with the switch
    /// counted, and one more 60-point button inserted at the end (index 13). Expected: refused as barFull, and the
    /// group does not change. Arithmetic: without the 148-point switch, 14 buttons take 14 x 60 = 840 and 13 gaps of
    /// 6 take 78, which is 918, and the room at 1034 points is 1034 - 28 = 1006, so it fits. With the switch the same
    /// row needs 840 + 148 + 84 = 1072. Why: the switch counts in every fit check, so an insert that would fit without
    /// it is refused.
    @Test("an insert that fits without the switch but not with it is refused as barFull")
    func insertFittingOnlyWithoutTheSwitchIsRefused() throws {
        var session = try EditFixtures.session(
            ConfigDocument.defaults, width: EditFixtures.fullFunctionKeysWidth)
        let extra = EditFixtures.button("extra", width: 60)
        let withExtra = PrebuiltGroups.functionKeys.items + [extra]
        let fitsWithoutSwitch = LayoutEngine.layout(
            withExtra, width: EditFixtures.fullFunctionKeysWidth, gap: BarMargins.gap,
            edgeInset: BarMargins.edgeInset, switchWidth: nil)
        #expect(fitsWithoutSwitch.dropped == 0)
        #expect(EditFixtures.droppedCount(withExtra, width: EditFixtures.fullFunctionKeysWidth) > 0)
        #expect(session.insert(extra, at: 13) == .refused(.barFull))
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.isDirty == false)
    }

    /// Input: the defaults, with the function-keys group shown at 1034 points. Expected: its 13 items hold no
    /// switchGroup button, and the inventory offers none either. Why: the group switch is drawn by the bar and is not
    /// an item, so the edit popup can neither offer, move nor remove an implicit switch.
    @Test("the implicit switch is never an item, and the inventory offers no switch of its own")
    func implicitSwitchIsNeverAnItemOrOffered() throws {
        let session = try EditFixtures.session(
            ConfigDocument.defaults, width: EditFixtures.fullFunctionKeysWidth)
        #expect(session.items.count == 13)
        #expect(session.items.contains(where: Self.isSwitch) == false)
        #expect(session.inventory.contains(where: Self.isSwitch) == false)
    }

    /// Input: the function-keys group of a file that holds the switch to media keys as its last item. Expected: the
    /// switch is an ordinary item of the session, and it is the last one. Why: a switch that the file holds is an item,
    /// so the rule above is about the implicit switch alone.
    @Test("a switch that the file holds is an ordinary item of its group")
    func fileSwitchIsAnOrdinaryItem() throws {
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items + [Self.switchToMedia])
        let session = try EditFixtures.session(config, width: 2000)
        #expect(session.items.count == 14)
        #expect(session.items.last == Self.switchToMedia)
    }

    /// Input: the 13 function-key items, and an insert at index 14 (one past the last place) and at index -1.
    /// Expected: both refused as invalidIndex, and the group does not change. Why: an insert may go after the last item
    /// at the most and before the first item at the least, so a place outside that range is refused.
    @Test("an insert past the last place or before the first is refused as invalidIndex")
    func insertOutsideTheItemsIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 2000)
        let extra = EditFixtures.button("extra", width: 60)
        let pastTheEnd = PrebuiltGroups.functionKeys.items.count + 1
        #expect(session.insert(extra, at: pastTheEnd) == .refused(.invalidIndex))
        #expect(session.insert(extra, at: -1) == .refused(.invalidIndex))
        #expect(session.items == PrebuiltGroups.functionKeys.items)
        #expect(session.isDirty == false)
    }

    /// Input: the 13 function-key items, and a move of Esc to index 13. Once Esc is taken out, 12 items remain, so
    /// the last place is index 12 and index 13 is past it. Expected: refused as invalidIndex, and the group does not
    /// change. Why: a move may go at most to the place after the last of the other items.
    @Test("a move past the last place is refused as invalidIndex")
    func moveOutsideTheItemsIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 2000)
        let pastTheEnd = PrebuiltGroups.functionKeys.items.count
        #expect(session.move("esc", to: pastTheEnd) == .refused(.invalidIndex))
        #expect(session.items == PrebuiltGroups.functionKeys.items)
    }

    /// Input: a function-keys group that holds the switch to media keys as its last item, and the media-keys group.
    /// Expected: the media-keys inventory offers the switch, the switch moves to the front of function-keys, and
    /// removing it keeps it in unused, since media-keys does not hold it. Why: a switch button is an ordinary custom
    /// item, so it is offered, movable and kept on removal.
    @Test("a switch button is offered by another group, moves within its group, and is kept on removal")
    func switchButtonIsAnOrdinaryCustomItem() throws {
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items + [Self.switchToMedia])
        let media = try EditFixtures.session(config, layer: PrebuiltGroups.mediaKeys.id, width: 2000)
        #expect(media.inventory.contains(Self.switchToMedia))
        var keys = try EditFixtures.session(config, width: 2000)
        #expect(keys.move("to-media", to: 0) == .applied)
        #expect(keys.items.first == Self.switchToMedia)
        #expect(keys.remove("to-media") == .applied)
        #expect(keys.items.contains(Self.switchToMedia) == false)
        #expect(keys.resultingConfig.unused == [Self.switchToMedia])
    }

    /// Input: a config whose coding group has no built-in version, and a session on coding. Expected: reset is refused
    /// as unknownGroup, and the draft does not change. Why: a group with no built-in items has nothing to restore, so
    /// reset refuses it with the same reason as a group that is not in the config.
    @Test("reset of a group with no built-in version is refused as unknownGroup")
    func resetOfAGroupWithoutABuiltInVersionIsRefused() throws {
        let coding = BarGroup(id: GroupID("coding")!, name: "Coding", items: [EditFixtures.button("run")])
        let config = ConfigDocument(groups: [PrebuiltGroups.functionKeys, coding])
        var session = try EditFixtures.session(config, layer: coding.id, width: 2000)
        #expect(session.reset(coding.id) == .refused(.unknownGroup))
        #expect(session.resultingConfig == config)
    }

    /// Input: the function-keys group, and a reset of the id `no-such-group`, which the config does not have.
    /// Expected: refused as unknownGroup, and the draft does not change. Why: a reset can only target a group of the
    /// config.
    @Test("reset of an id that is not a group is refused as unknownGroup")
    func resetOfAnUnknownIDIsRefused() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 2000)
        #expect(session.reset(GroupID("no-such-group")!) == .refused(.unknownGroup))
        #expect(session.isDirty == false)
    }

    /// Input: a draft that keeps one button which opens `install.sh`, a script the writer refuses, saved over the
    /// defaults that the session started with. Expected: `.failed` with the message "Could not encode the draft for
    /// config.json: openURL cannot open a script: 'file:///Applications/install.sh'.", and nothing is written. Why: the
    /// message names the file and the reason, so the user knows what to fix, and a draft that the reader would refuse
    /// is never written.
    @Test("a draft the writer refuses is not saved, and the message names the file and the reason")
    func unencodableDraftNamesTheFileAndTheReason() {
        let script = URL(string: "file:///Applications/install.sh")!
        let run = BarItem(id: "install", kind: .button(.openURL(script)), title: "Install")
        let draft = ConfigDocument(groups: PrebuiltGroups.all, unused: [run])
        let access = FakeConfigFiles()
        let outcome = EditSave.save(
            draft: draft, loaded: ConfigDocument.defaults, entryData: nil,
            fileURL: URL(fileURLWithPath: "/tmp/config.json"), access: access)
        let expected =
            "Could not encode the draft for config.json: "
            + "openURL cannot open a script: 'file:///Applications/install.sh'."
        #expect(outcome == .failed(message: expected))
        #expect(access.writes.isEmpty)
    }
}
