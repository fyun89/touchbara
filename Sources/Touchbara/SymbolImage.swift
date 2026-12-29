import AppKit

/// SF Symbol images: template images at the bar's symbol size, and the template icons of the menu's rows.
enum SymbolImage {
    /// The image for an SF Symbol name, or nil when there is no name or the system does not know it. A nil image
    /// means the item shows its title alone.
    static func make(named name: String?, description: String) -> NSImage? {
        guard let name, let image = NSImage(systemSymbolName: name, accessibilityDescription: description)
        else {
            return nil
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: BarTheme.symbolPointSize, weight: .medium)
        let configured = image.withSymbolConfiguration(configuration) ?? image
        configured.isTemplate = true
        return configured
    }

    /// The first name in `candidates` for which the system knows an SF Symbol,
    /// or nil when it knows none of them.
    static func firstKnownName(in candidates: [String]) -> String? {
        candidates.first { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil }
    }

    /// The icon of a menu row: the first name in `candidates` the system knows, as a template image at the
    /// system's standard menu image size, or nil when it knows none of them. No point size is set, so the
    /// menu sizes the icon by itself, and the template makes it the menu's own colour.
    static func menuIcon(candidates: [String], description: String) -> NSImage? {
        guard let name = firstKnownName(in: candidates) else {
            return nil
        }
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: description) else {
            return nil
        }
        image.isTemplate = true
        return image
    }
}
