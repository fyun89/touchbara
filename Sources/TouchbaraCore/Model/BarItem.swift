/// One control on the bar. `id` should be unique within its layer; Core does not check this.
public struct BarItem: Equatable, Sendable {
    public let id: String
    public let kind: ItemKind
    public let title: String
    /// The SF Symbol name, or nil for no icon.
    public let symbol: String?
    /// The colour of the symbol, or nil for the default colour. Only a symbol takes a colour.
    public let symbolColor: HexColor?
    /// The app icon or picture the button shows, or nil for none. An image wins over a symbol when the button is drawn.
    public let image: ItemImage?
    /// The width the config sets, or nil for Auto, which takes the kind's base width.
    /// Only this value is saved.
    public let explicitWidth: ItemWidth?
    /// The apps a macro button works in, by bundle id, in file order. Empty means any app. Only a Type Text or Run
    /// Steps button keeps a list, and every other item has none.
    public let worksIn: [String]

    /// The width the bar lays out with: the explicit width, else the kind's own default width.
    public var width: ItemWidth {
        explicitWidth ?? kind.defaultWidth
    }

    /// A nil `width` is Auto: the item has no explicit width and takes the kind's default width. An empty `worksIn`
    /// means the item works in any app.
    public init(
        id: String, kind: ItemKind, title: String = "", symbol: String? = nil, symbolColor: HexColor? = nil,
        image: ItemImage? = nil, width: ItemWidth? = nil, worksIn: [String] = []
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.symbol = symbol
        self.symbolColor = symbolColor
        self.image = image
        self.explicitWidth = width
        self.worksIn = worksIn
    }

    /// The one way a changed copy of an item is made. The copy keeps every field the item has (the kind, title, symbol,
    /// symbol colour, image and Works in list), so a rebuild cannot drop one. Only what is given changes: the id and
    /// the title when they are passed, and the explicit width, where nil is Auto.
    func copy(id: String? = nil, title: String? = nil, explicitWidth: ItemWidth?) -> BarItem {
        BarItem(
            id: id ?? self.id, kind: kind, title: title ?? self.title, symbol: symbol,
            symbolColor: symbolColor, image: image, width: explicitWidth, worksIn: worksIn)
    }
}
