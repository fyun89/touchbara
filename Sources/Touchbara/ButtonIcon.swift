import AppKit
import TouchbaraCore

/// The icon a button draws, decided once for every caller: the picture or app icon when the bar
/// can draw it, else the symbol when the system knows its name, else no icon. The bar, the preview and the Settings
/// lists all ask here, so a missing picture falls back and the labels rule reads "has icon" the same way everywhere.
struct ButtonIcon {
    /// The side, in points, of a picture or an app icon on the bar. A symbol keeps
    /// `BarTheme.symbolPointSize`.
    static let barSide: CGFloat = 18

    /// Which icon is drawn: the picture or app icon, the symbol, or none.
    let choice: IconChoice
    /// The image the icon slot draws for `choice`, and nil when no icon is drawn.
    let image: NSImage?

    /// True when an icon is drawn. It is the fact the labels rule asks for, and it is `BarItem.hasIcon` for a
    /// bar item, since both read `IconChoice`.
    var hasIcon: Bool {
        choice != .noIcon
    }

    /// The icon of a bar item, drawn `side` points high: the bar draws it at `barSide`, and the sheet's Icon
    /// row at 16 pt. The symbol is the system symbol for the item's symbol name, or nil when the system
    /// knows no such name. `pictures` reads the picture files. A nil `pictures` reads none, so a missing
    /// picture falls back.
    static func resolve(for item: BarItem, pictures: ItemPictures?, side: CGFloat = barSide) -> ButtonIcon {
        let symbol = SymbolImage.make(named: item.symbol, description: item.title)
        let picture = picture(for: item.image, appURL: item.openedAppURL, pictures: pictures, side: side)
        let choice = item.iconChoice(symbolKnown: symbol != nil, imageDrawable: picture != nil)
        return make(choice: choice, symbol: symbol, picture: picture)
    }

    /// The icon of a Functions row, drawn `side` points high. The symbol is the one the row's cell built for the row's
    /// symbol name, and the rule is the one a bar item follows.
    static func resolve(
        for row: FunctionsRow, symbol: NSImage?, pictures: ItemPictures?, side: CGFloat
    ) -> ButtonIcon {
        let picture = picture(for: row.image, appURL: row.appURL, pictures: pictures, side: side)
        let choice = row.iconChoice(symbolKnown: symbol != nil, imageDrawable: picture != nil)
        return make(choice: choice, symbol: symbol, picture: picture)
    }

    /// The icon of the app at `url`, drawn `side` points high in the app's own colours, so it is never a template and
    /// never tinted. Nil when no file is at `url`, and then an app button falls back to its symbol.
    static func appIcon(at url: URL, side: CGFloat) -> NSImage? {
        let path = url.path(percentEncoded: false)
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: side, height: side)
        icon.isTemplate = false
        return icon
    }

    /// The picture an item or row draws: the picture file of `image` from `pictures`, or the icon of the app it opens,
    /// or nil when it holds no image or the image cannot be drawn.
    private static func picture(
        for image: ItemImage?, appURL: URL?, pictures: ItemPictures?, side: CGFloat
    ) -> NSImage? {
        switch image {
        case .none:
            return nil
        case .some(.appIcon):
            return appURL.flatMap { appIcon(at: $0, side: side) }
        case .some(.picture(let name)):
            return pictures?.picture(named: name, side: side)
        }
    }

    /// The icon for `choice`: the picture for an image, the symbol for a symbol, and no image for no icon.
    private static func make(choice: IconChoice, symbol: NSImage?, picture: NSImage?) -> ButtonIcon {
        switch choice {
        case .image:
            return ButtonIcon(choice: .image, image: picture)
        case .symbol:
            return ButtonIcon(choice: .symbol, image: symbol)
        case .noIcon:
            return ButtonIcon(choice: .noIcon, image: nil)
        }
    }
}
