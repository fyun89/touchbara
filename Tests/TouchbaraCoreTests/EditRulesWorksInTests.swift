import Testing

@testable import TouchbaraCore

/// The edit rules read a Works in list as part of an item's definition, as they read a changed title.
/// A built-in with another list is another item, and a custom item is the same only when it is equal, list included.
@Suite("Edit rules and the Works in list")
struct EditRulesWorksInTests {
    private static let terminal = "com.apple.Terminal"

    /// The same item as `item` in every field except its Works in list, which is `worksIn`.
    private static func withList(_ item: BarItem, _ worksIn: [String]) -> BarItem {
        BarItem(
            id: item.id, kind: item.kind, title: item.title, symbol: item.symbol,
            symbolColor: item.symbolColor, image: item.image, width: item.explicitWidth, worksIn: worksIn)
    }

    /// Input: a built-in button (the second Function Keys button) and the same button with the list Terminal.
    /// Expected: they are not the same item. Why: a built-in is matched by its definition, which includes the list,
    /// so a copy that works in one app is not the built-in.
    @Test("a built-in with a changed Works in list is another item")
    func builtInWithAChangedListIsAnotherItem() {
        let builtIn = PrebuiltGroups.functionKeys.items[1]
        #expect(!EditRules.isSameItem(builtIn, Self.withList(builtIn, [Self.terminal])))
    }

    /// Input: a custom Type Text button and the same button with the list Terminal. Expected: they are not the
    /// same item. Why: a custom item is the same only when it is equal, and the list is part of equality.
    @Test("a custom macro that differs only in its Works in list is another item")
    func customMacroWithAChangedListIsAnotherItem() {
        let plain = BarItem(id: "approve", kind: .button(.typeText("Approve")), title: "Approve")
        #expect(!EditRules.isSameItem(plain, Self.withList(plain, [Self.terminal])))
    }

    /// Input: a built-in button and a copy of it that keeps the built-in's own list. Expected: the same item. Why:
    /// an unchanged list is the same definition, so the copy still matches the built-in.
    @Test("a built-in copy that keeps its own list is the same item")
    func builtInCopyWithItsOwnListIsTheSameItem() {
        let builtIn = PrebuiltGroups.functionKeys.items[1]
        #expect(EditRules.isSameItem(builtIn, Self.withList(builtIn, builtIn.worksIn)))
    }
}
