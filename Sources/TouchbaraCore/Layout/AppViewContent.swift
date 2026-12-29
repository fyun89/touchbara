import CoreGraphics

/// What the bar draws for an app view at one width and page: the items of the page, which end with the More when the
/// view has more than one page, and the words and kept titles its buttons read. Pure: the same preset, width and page
/// give the same content every time, so the bar draws it with no rule of its own.
public struct AppViewContent: Equatable, Sendable {
    /// The items to draw, in order: the page `AppViewFit.fit` shows, with the More last when the view is paged.
    public let items: [BarItem]
    /// The tooltip and the accessible name of each button of the page, by its item id. A button with preset help has
    /// that help. A button the compact row cut to its symbol with no preset help has its full title, so it is never a
    /// blank control. A spacer and the More have no word.
    public let help: [String: String]
    /// The ids of the buttons that keep their title when the view is compact or the labels are off: the buttons that
    /// type a word.
    public let keptTitles: Set<String>
    /// The bundle id of the app the view is for, which the press guard of its buttons reads: a press goes on only while
    /// that app is in front (`PressGuard`). The same on every page.
    public let targetBundleID: String

    /// The content of `preset` at `width`, showing `page`, which `AppViewFit.fit` wraps into the pages the view has.
    public init(preset: AppPreset, width: CGFloat, page: Int) {
        let fit = AppViewFit.fit(preset.items, keptTitles: preset.keptTitles, width: width, page: page)
        items = fit.items
        keptTitles = preset.keptTitles
        targetBundleID = preset.bundleID
        help = Self.words(shown: fit.items, original: preset.items, presetHelp: preset.help)
    }

    /// The app view as the bar draws it: its content on `page` at `width` when the app view is the view on screen,
    /// the bar is not edited and an app with a preset is in front, and nil otherwise. Pure: the caller says what is
    /// on screen.
    public static func drawn(
        isEditing: Bool, isAppViewShown: Bool, preset: AppPreset?, width: CGFloat, page: Int
    ) -> AppViewContent? {
        guard !isEditing, isAppViewShown, let preset else { return nil }
        return AppViewContent(preset: preset, width: width, page: page)
    }

    /// The words of the shown items. Each gets its preset help, or else, when the compact row cut its title away, its
    /// full title from `original`. An item with no title and no help gets no word.
    private static func words(
        shown: [BarItem], original: [BarItem], presetHelp: [String: String]
    ) -> [String: String] {
        let fullTitles = Dictionary(
            original.map { ($0.id, $0.title) }, uniquingKeysWith: { first, _ in first })
        var words: [String: String] = [:]
        for item in shown {
            if let text = presetHelp[item.id] {
                words[item.id] = text
            } else if item.title.isEmpty, let title = fullTitles[item.id], !title.isEmpty {
                words[item.id] = title
            }
        }
        return words
    }
}
