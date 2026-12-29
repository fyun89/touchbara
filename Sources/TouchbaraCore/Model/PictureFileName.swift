/// The rule a picture's file name in `images/` has to pass. Only a name that passes it is ever read.
public enum PictureFileName {
    /// True when `name` is a plain file name: not empty, with no slash, no `..` and no leading dot. Such a name stays
    /// inside `images/`, so only a name that passes this is ever read from it.
    public static func isPlain(_ name: String) -> Bool {
        !name.isEmpty && !name.contains("/") && !name.contains("..") && !name.hasPrefix(".")
    }

    /// The name a picture of the item `itemID` is saved under in `images/`: the item id, a dash, `hash`, and
    /// `.png`. `hash` is the eight lowercase hex digits the caller takes from the content hash of the picture, so the
    /// same picture of an item always gets the same name, and another picture gets another name.
    public static func name(forItem itemID: String, hash: String) -> String {
        "\(itemID)-\(hash).png"
    }

    /// True when `name` is the Touchbara name of the item `itemID`: `name(forItem:hash:)` for some hash of eight
    /// lowercase hex digits. Any other name, a hand-named file included, is not, so the sweep never moves it.
    public static func isTouchbaraName(_ name: String, forItem itemID: String) -> Bool {
        let prefix = "\(itemID)-"
        let suffix = ".png"
        guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return false }
        let hash = name.dropFirst(prefix.count).dropLast(suffix.count)
        return hash.count == hashLength && hash.allSatisfy(isLowercaseHex)
    }

    /// The eight digits of a content hash in a picture's name.
    private static let hashLength = 8

    /// A digit or a lowercase letter from a to f, which is all a content hash is written with.
    private static func isLowercaseHex(_ character: Character) -> Bool {
        ("0"..."9").contains(character) || ("a"..."f").contains(character)
    }
}
