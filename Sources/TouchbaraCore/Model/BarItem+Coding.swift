/// Readable JSON form of one item, for example
/// `{"type":"button","id":"safari","title":"Safari","symbol":"safari","action":{...}}`,
/// `{"type":"toggle","id":"awake","setting":"keepDisplayAwake"}`,
/// `{"type":"slider","id":"volume","setting":"outputVolume"}` and `{"type":"spacer","id":"gap"}`.
/// `title` defaults to empty, `symbol` to none and `width` to Auto, which is the kind's default width. Only an explicit
/// width is written, so Auto items stay without a width key.
///
/// The icon keys: `symbolColor` is `#RRGGBB` and is read and written only beside a `symbol`, and `image` is
/// the word `appIcon` or `{"file":"<name>"}` for a picture in `images/`. A colour or an image that does not read is
/// ignored, never an error, so a hand edit cannot refuse the file. When both a symbol and an image are set, the file
/// keeps both.
///
/// The Works in key `worksIn` is a list of app ids. It is read and written only for a Type Text or Run Steps button,
/// and an empty list is not written, so a button that works in any app keeps its file form.
extension BarItem: Codable {
    private enum Keys: String, CodingKey {
        case type
        case id
        case title
        case symbol
        case symbolColor
        case image
        case width
        case action
        case setting
        case worksIn
    }

    /// The file form of a picture, `{"file":"button-x-1a2b3c4d.png"}`.
    private struct PictureFile: Codable {
        let file: String
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let type = try container.decode(String.self, forKey: .type)
        let id = try container.decode(String.self, forKey: .id)
        let kind = try Self.decodeKind(type: type, from: container)
        let title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        let symbol = try container.decodeIfPresent(String.self, forKey: .symbol)
        let symbolColor = symbol == nil ? nil : Self.decodeSymbolColor(container)
        let image = Self.decodeImage(container)
        let width = try container.decodeIfPresent(ItemWidth.self, forKey: .width)
        let worksIn = try Self.decodeWorksIn(kind: kind, from: container)
        self.init(
            id: id, kind: kind, title: title, symbol: symbol, symbolColor: symbolColor, image: image,
            width: width, worksIn: worksIn)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(id, forKey: .id)
        if !title.isEmpty {
            try container.encode(title, forKey: .title)
        }
        try container.encodeIfPresent(symbol, forKey: .symbol)
        // Only a symbol takes a colour, so a colour is written beside one, as the reader keeps it only then.
        if symbol != nil, let symbolColor {
            try container.encode(symbolColor.hex, forKey: .symbolColor)
        }
        try Self.encodeImage(image, into: &container)
        try container.encodeIfPresent(explicitWidth, forKey: .width)
        switch kind {
        case .button(let action):
            try container.encode("button", forKey: .type)
            try container.encode(action, forKey: .action)
            if Self.takesWorksIn(action), !worksIn.isEmpty {
                try container.encode(worksIn, forKey: .worksIn)
            }
        case .toggle(let setting):
            try container.encode("toggle", forKey: .type)
            try container.encode(setting, forKey: .setting)
        case .slider(let setting):
            try container.encode("slider", forKey: .type)
            try container.encode(setting, forKey: .setting)
        case .spacer:
            try container.encode("spacer", forKey: .type)
        }
    }

    private static func decodeKind(type: String, from container: KeyedDecodingContainer<Keys>) throws
        -> ItemKind
    {
        switch type {
        case "button":
            return .button(try container.decode(BarAction.self, forKey: .action))
        case "toggle":
            return .toggle(try decodeSetting(expected: .flag, type: type, from: container))
        case "slider":
            return .slider(try decodeSetting(expected: .level, type: type, from: container))
        case "spacer":
            return .spacer
        default:
            let message = "unknown item type '\(ConfigDocument.echoed(type))'"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
    }

    /// The actions that take a Works in list: Type Text and Run Steps, the two macro actions.
    private static func takesWorksIn(_ action: BarAction) -> Bool {
        switch action {
        case .typeText, .steps:
            return true
        default:
            return false
        }
    }

    /// The Works in list of a button. Only a Type Text or Run Steps button reads it, and any other action reads it as
    /// nothing, so a key on it is never an error. The list is read in file order with repeats dropped. An empty app
    /// id is refused, because it names no app, and a value that is not a list of text refuses the button.
    private static func decodeWorksIn(
        kind: ItemKind, from container: KeyedDecodingContainer<Keys>
    ) throws -> [String] {
        guard case .button(let action) = kind, takesWorksIn(action) else {
            return []
        }
        guard let apps = try container.decodeIfPresent([String].self, forKey: .worksIn) else {
            return []
        }
        if apps.contains("") {
            let message = "worksIn has an empty app id, which names no app"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
        var seen: Set<String> = []
        return apps.filter { seen.insert($0).inserted }
    }

    private static func decodeSetting(
        expected: SettingKind, type: String, from container: KeyedDecodingContainer<Keys>
    ) throws -> SettingID {
        let name = try container.decode(String.self, forKey: .setting)
        let setting = try CodingHelpers.named(
            SettingID.self, name, what: "setting", path: container.codingPath)
        guard setting.kind == expected else {
            let message = "\(type) needs a \(expected) setting, but '\(name)' is a \(setting.kind) setting"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
        return setting
    }

    /// The symbol colour, read as `#RRGGBB`. Any other value, or a value of another kind, reads as no colour, so the
    /// button draws in the default colour and the file is not refused.
    private static func decodeSymbolColor(_ container: KeyedDecodingContainer<Keys>) -> HexColor? {
        guard let text = try? container.decodeIfPresent(String.self, forKey: .symbolColor) else {
            return nil
        }
        return HexColor(hex: text)
    }

    /// The image, read from its file form. The word `appIcon` is the app icon, and `{"file":name}` is a picture. Any
    /// other form reads as no image. A picture name is kept as it is written: the picture rule decides later whether
    /// `images/` is read for it, so a name that leaves `images/` still reads as a picture here.
    private static func decodeImage(_ container: KeyedDecodingContainer<Keys>) -> ItemImage? {
        if let word = try? container.decodeIfPresent(String.self, forKey: .image) {
            return word == "appIcon" ? .appIcon : nil
        }
        guard let picture = try? container.decodeIfPresent(PictureFile.self, forKey: .image) else {
            return nil
        }
        return .picture(picture.file)
    }

    /// Writes the image in its file form: the word `appIcon`, or `{"file":name}` for a picture. No image writes no key.
    private static func encodeImage(
        _ image: ItemImage?, into container: inout KeyedEncodingContainer<Keys>
    ) throws {
        guard let image else {
            return
        }
        switch image {
        case .appIcon:
            try container.encode("appIcon", forKey: .image)
        case .picture(let name):
            try container.encode(PictureFile(file: name), forKey: .image)
        }
    }
}
