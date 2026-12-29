import Foundation

/// The categories of the preset icon list, in the order the icon popover shows them. The raw value is the
/// heading as the popover names it.
public enum PresetIconCategory: String, CaseIterable, Sendable {
    case general = "General"
    case appsAndWindows = "Apps and windows"
    case webAndTalk = "Web and talk"
    case files = "Files"
    case timeAndCalendar = "Time and calendar"
    case media = "Media"
    case devices = "Devices"
    case toolsAndCode = "Tools and code"
    case arrowsAndActions = "Arrows and actions"
    case weatherAndPlaces = "Weather and places"

    /// The heading of the category, as the popover names it.
    public var title: String {
        rawValue
    }
}

/// One preset icon: the SF Symbol the button draws, the readable name the popover shows and reads aloud, the words
/// a search also matches, and the category it sits under.
public struct PresetIcon: Equatable, Sendable {
    public let symbol: String
    public let name: String
    public let words: [String]
    public let category: PresetIconCategory

    public init(symbol: String, name: String, words: [String], category: PresetIconCategory) {
        self.symbol = symbol
        self.name = name
        self.words = words
        self.category = category
    }
}

/// One heading of the icon popover during a search: a category and the icons of it that match.
public struct PresetIconSection: Equatable, Sendable {
    public let category: PresetIconCategory
    public let icons: [PresetIcon]

    public init(category: PresetIconCategory, icons: [PresetIcon]) {
        self.category = category
        self.icons = icons
    }
}

/// The preset icon rules: the sections the popover draws for a search, and the search itself. The list
/// itself is in `PresetIconList.swift`. Pure, so the popover asks Core and works nothing out for itself.
public enum PresetIcons {
    /// The icons that match `query`, under their categories in the order the popover shows them. The query is trimmed
    /// and split at spaces, and every word must appear in the icon's readable name or one of its search words, ignoring
    /// case and diacritics, so the order of the words does not matter. An empty query matches every icon. A category
    /// with no match is left out.
    public static func sections(matching query: String) -> [PresetIconSection] {
        let words = searchWords(in: query)
        return PresetIconCategory.allCases.compactMap { category in
            let icons = all.filter { $0.category == category && matches($0, words: words) }
            return icons.isEmpty ? nil : PresetIconSection(category: category, icons: icons)
        }
    }

    /// The words of a query: the text split at spaces, each folded for case and diacritics.
    private static func searchWords(in query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map { fold(String($0)) }
    }

    /// True when every word appears in the folded readable name or search words of the icon. No words match everything.
    private static func matches(_ icon: PresetIcon, words: [String]) -> Bool {
        let text = fold(([icon.name] + icon.words).joined(separator: " "))
        return words.allSatisfy { text.contains($0) }
    }

    /// The text with case and diacritics removed, so that `Café` and `cafe` compare equal.
    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
