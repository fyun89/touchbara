/// The title a bar button draws for an item, and the words the item is known by. An item with no symbol and no title
/// draws its id, so that its button is never a blank control. The rule is decided here, in Core, so that it is tested:
/// `BarItemLabel` asks it for the title a button draws, the words of a hidden title and the full text of a tooltip.
public enum BarItemText {
    /// The title a button draws for `item`, before the labels setting hides it. An item with a symbol draws its own
    /// title, which is empty when it has none, so that its symbol stands alone. An item with no symbol draws its words.
    public static func shownTitle(for item: BarItem, hasSymbol: Bool) -> String {
        hasSymbol ? item.title : words(for: item)
    }

    /// The words an item is known by: its title, or its id when the title is empty. They are the text of a hidden
    /// title, and the full text a tooltip gives when the bar cuts the title short. An item with a symbol and no title
    /// draws no title, so nothing of its id is ever cut; its words only show as a hidden title.
    public static func words(for item: BarItem) -> String {
        item.title.isEmpty ? item.id : item.title
    }
}
