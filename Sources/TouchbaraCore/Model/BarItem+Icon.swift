import Foundation

/// What a button draws as its icon. The rule is `IconChoice.choose`. These members ask it for an item, so every
/// caller reads one rule.
extension BarItem {
    /// The icon the item draws. `symbolKnown` says the system knows the item's symbol name. `imageDrawable` says
    /// the bar can draw the item's picture or app icon, which is false for a picture file that is missing or
    /// unreadable.
    public func iconChoice(symbolKnown: Bool, imageDrawable: Bool) -> IconChoice {
        IconChoice.choose(
            hasImage: image != nil, imageDrawable: imageDrawable, hasSymbol: symbol != nil,
            symbolKnown: symbolKnown)
    }

    /// True when the button draws an icon, which is the fact the labels rule (`AppearanceRules.showsTitle`) asks
    /// for: an icon that cannot be drawn does not count, so the title of such a button stays.
    public func hasIcon(symbolKnown: Bool, imageDrawable: Bool) -> Bool {
        iconChoice(symbolKnown: symbolKnown, imageDrawable: imageDrawable) != .noIcon
    }

    /// True when the item names an icon: a symbol name or a picture, the app icon included. It does not ask
    /// whether the bar can draw the icon; `hasIcon(symbolKnown:imageDrawable:)` answers that question.
    public var hasIconSource: Bool {
        symbol != nil || image != nil
    }

    /// The colour the drawn symbol takes, or nil when it takes none. Only a symbol takes the item's
    /// colour, and only on an enabled button: a disabled button draws its symbol in the disabled grey, whatever
    /// its colour.
    public func drawnSymbolColor(for choice: IconChoice, enabled: Bool) -> HexColor? {
        guard choice == .symbol, enabled else { return nil }
        return symbolColor
    }

    /// The app file the button opens, when it is an Open App button for an app (a file URL whose name ends in
    /// `.app`). Nil for every other button, including one that opens a document or a website, since only an app
    /// has an icon the App Icon may show.
    public var openedAppURL: URL? {
        guard case .button(.openURL(let url)) = kind else { return nil }
        return url.isFileURL && url.pathExtension == "app" ? url : nil
    }
}
