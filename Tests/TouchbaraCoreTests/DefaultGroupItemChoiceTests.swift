import Testing

@testable import TouchbaraCore

/// The group ids of the two prebuilt groups the item tests name.
private let functionKeys = PrebuiltGroups.functionKeys.id
private let mediaKeys = PrebuiltGroups.mediaKeys.id

/// Each item of the Default Group pop-up makes the choice the pop-up lists it for: a group makes that group the
/// Default Group, and App Group makes App Group. The pop-up lists the groups in config order, then App Group.
@Suite("The choice each item of the Default Group pop-up makes")
struct DefaultGroupItemChoiceTests {
    /// Input: a group item for media keys. Expected: the choice of that group. Why: a pick of the group makes it the
    /// Default Group, which the writer takes as `.group`.
    @Test("a group item makes its group the Default Group")
    func aGroupItemMakesItsGroup() {
        let item = ViewMenuItem(view: mediaKeys, title: "Media Keys", symbolCandidates: [])
        #expect(DefaultGroupItem.group(item).choice == .group(mediaKeys))
    }

    /// Input: the App Group item. Expected: App Group. Why: the App Group item is the choice that turns the bar's own
    /// app views on.
    @Test("the App Group item makes App Group")
    func theAppGroupItemMakesAppGroup() {
        #expect(DefaultGroupItem.appGroup.choice == .appGroup)
    }

    /// Input: a pop-up of the two prebuilt groups, with App Group selected. Expected: the choices of its items are
    /// function keys, media keys and then App Group, the order the pop-up lists them. Why: a pick reads the choice of
    /// the item it lands on, so the items must keep the order of the pop-up.
    @Test("the items of the pop-up make their choices in the order the pop-up lists them")
    func theItemsMakeTheirChoicesInOrder() {
        let groups = [
            ViewMenuItem(view: functionKeys, title: "Function Keys", symbolCandidates: []),
            ViewMenuItem(view: mediaKeys, title: "Media Keys", symbolCandidates: [])
        ]
        let popUp = DefaultGroupPopUp(groups: groups, selected: .appGroup)
        #expect(popUp.items.map(\.choice) == [.group(functionKeys), .group(mediaKeys), .appGroup])
    }
}
