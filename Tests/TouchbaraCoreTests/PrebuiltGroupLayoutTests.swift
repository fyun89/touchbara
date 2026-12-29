import Foundation
import Testing

@testable import TouchbaraCore

/// The shipped groups (`PrebuiltGroups`) as the bar lays them out. The group switch is not an item, so no row ends
/// with a switch button: the bar draws it, 148 points wide, when there are two or more groups.
@Suite("Prebuilt group layouts")
struct PrebuiltGroupLayoutTests {
    /// Width of the virtual Touch Bar measured on the development Mac (1085 x 30 points).
    static let probedTouchBarWidth: CGFloat = 1085

    static func keyCode(of item: BarItem) -> UInt16? {
        guard case .button(.keystroke(let code, _)) = item.kind else { return nil }
        return code
    }

    @Test("the function key row is Esc (code 53) then F1 to F12 with their Mac key codes")
    func functionKeyCodes() {
        // Input: the function-keys group. Expected: its thirteen items carry the key codes Esc (53), then F1 to F12.
        // Why: each key code is the Mac virtual key code, so the bar presses the same key the keyboard does.
        let items = PrebuiltGroups.functionKeys.items
        // HIToolbox Events.h: kVK_F9 is 0x65 (101) and kVK_F10 is 0x6D (109).
        let expected: [UInt16?] = [53, 122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        #expect(items.map { PrebuiltGroupLayoutTests.keyCode(of: $0) } == expected)
    }

    @Test("the function key row has Esc and twelve function keys, and no switch button")
    func functionKeyRowShape() {
        // Input: the function-keys group. Expected: 13 items, Esc first, F1 second and F12 last, with no trailing
        // switch item. Why: the group switch is drawn by the bar, not stored as an item, so 13 + 1 = 14
        // placements when the bar has two groups, and the count of items is 13.
        let items = PrebuiltGroups.functionKeys.items
        #expect(items.count == 13)
        #expect(items.first?.title == "Esc")
        #expect(items[1].title == "F1")
        #expect(items[12].title == "F12")
    }

    @Test(
        "the media keys group has the media keys, volume, mute, keep-awake, two custom buttons and no switch")
    func mediaKeysGroupContents() {
        // Input: the media-keys group. Expected: 8 items in this order: previous, play, next, volume (a slider), mute,
        // keep-awake, Safari and Calculator, with no trailing switch item. Why: the group is named
        // Media Keys, and the switch to it is drawn by the bar.
        let items = PrebuiltGroups.mediaKeys.items
        #expect(items.count == 8)
        #expect(items[0].kind == .button(.mediaKey(.previous)))
        #expect(items[1].kind == .button(.mediaKey(.playPause)))
        #expect(items[2].kind == .button(.mediaKey(.next)))
        #expect(items[3].kind == .slider(.outputVolume))
        #expect(items[4].kind == .toggle(.outputMute))
        #expect(items[5].kind == .toggle(.keepDisplayAwake))
        #expect(items[6].kind == .button(.openURL(URL(string: "file:///Applications/Safari.app")!)))
        #expect(
            items[7].kind == .button(.openURL(URL(string: "file:///System/Applications/Calculator.app")!)))
    }

    @Test("item ids are unique within each group")
    func idsAreUnique() {
        // Input: each prebuilt group's items. Expected: no two items in one group share an id. Why: a config
        // keys its edits by item id, so a repeated id would make one item stand for two.
        for group in PrebuiltGroups.all {
            let ids = group.items.map(\.id)
            #expect(Set(ids).count == ids.count, "\(group.id.rawValue)")
        }
    }

    @Test("both prebuilt groups fit the probed Touch Bar width without dropping anything")
    func layersFitTouchBar() {
        // Input: each prebuilt group at 1085 points with the 148 point group switch passed. Expected: nothing
        // dropped. Why: the switch counts in every fit check, so the check covers the real bar. Arithmetic: the
        // function-key row is 13 buttons of 60 (780) and the switch (148), 928 in all, and 1034 with the bar margins
        // (EditFixtures.fullFunctionKeysWidth). The media keys row is 7 buttons of 60, a slider of 240 and the switch:
        // 60 * 7 + 240 + 148 = 808 in all.
        for group in PrebuiltGroups.all {
            let result = LayoutEngine.layout(
                group.items, width: PrebuiltGroupLayoutTests.probedTouchBarWidth,
                switchWidth: ItemDefaults.groupSwitchWidth)
            #expect(result.dropped == 0, "\(group.id.rawValue)")
        }
    }
}
