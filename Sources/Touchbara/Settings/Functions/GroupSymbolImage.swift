import AppKit

/// The SF Symbol images of the group views: the group rows, the icon grid and the footer draw their symbols
/// through this one helper, so each symbol is a template image that takes the colour of the control showing it.
enum GroupSymbolImage {
    /// The SF Symbol `name` as a template image of `pointSize` points, with `description` as its accessibility
    /// description, or nil when the system knows no such symbol.
    static func template(named name: String, pointSize: CGFloat, description: String) -> NSImage? {
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: description) else {
            return nil
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        let sized = image.withSymbolConfiguration(configuration) ?? image
        sized.isTemplate = true
        return sized
    }

    /// The first of `names` the system knows, as a template image of `pointSize` points, or nil when it knows none of
    /// them. A group lists its symbol names best first, and the pop-ups show the first one the system has.
    static func firstTemplate(among names: [String], pointSize: CGFloat, description: String) -> NSImage? {
        for name in names {
            if let image = template(named: name, pointSize: pointSize, description: description) {
                return image
            }
        }
        return nil
    }
}
