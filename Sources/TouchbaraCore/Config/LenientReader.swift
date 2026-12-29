import CoreGraphics
import Foundation

/// Reads the values of a version 2 file leniently. A value of the wrong kind, or outside its range,
/// warns and takes its default for this run, and the file still loads. A missing value or null takes the
/// default with no warning. Each warning names its field, the value and the value this run uses.
struct LenientReader {
    /// The warnings of this read, in the order they were found.
    private var found: [ConfigWarning] = []

    /// The warnings sorted by field and then by message, so that a read always gives the same list.
    var sortedWarnings: [ConfigWarning] {
        found.sorted { ($0.field, $0.message) < ($1.field, $1.message) }
    }

    /// Records a warning for `field`. The reader builds each message from the value it refers to.
    mutating func warn(_ field: String, _ message: String) {
        found.append(ConfigWarning(field: field, message: message))
    }

    /// `bar.height`: a number of points inside the bar height range. Any other value takes the default
    /// height.
    mutating func barHeight(_ value: JSONValue?) -> CGFloat {
        let fallback = ConfigDocument.defaultBarHeight
        guard let value, value != .null else { return fallback }
        let uses = "This run uses \(ReaderText.plain(Double(fallback)))."
        guard case .number(let number) = value else {
            let message = "\(ReaderText.subject(Field.barHeight, value)) is not a number. \(uses)"
            return refuse(Field.barHeight, message, fallback)
        }
        let range = ConfigDocument.barHeightRange
        guard range.contains(CGFloat(number)) else {
            let bounds = ReaderText.bounds(Double(range.lowerBound), Double(range.upperBound))
            let message = "\(Field.barHeight) \(ReaderText.plain(number)) is outside \(bounds). \(uses)"
            return refuse(Field.barHeight, message, fallback)
        }
        return CGFloat(number)
    }

    /// `appearance.style`: `classic` or `glass`. Any other value takes classic.
    mutating func style(_ value: JSONValue?) -> Appearance.Style {
        let fallback = Appearance.defaults.style
        guard let value, value != .null else { return fallback }
        if case .string(let name) = value, let style = Appearance.Style(rawValue: name) {
            return style
        }
        let uses = "This run uses \(fallback.rawValue)."
        let message = "\(ReaderText.subject(Field.style, value)) is not classic or glass. \(uses)"
        return refuse(Field.style, message, fallback)
    }

    /// `appearance.labels`: true or false. Any other value takes the default, which shows the labels.
    mutating func labels(_ value: JSONValue?) -> Bool {
        let fallback = Appearance.defaults.labels
        guard let value, value != .null else { return fallback }
        if case .bool(let flag) = value { return flag }
        let uses = fallback ? "This run shows labels." : "This run hides labels."
        let message = "\(ReaderText.subject(Field.labels, value)) is not true or false. \(uses)"
        return refuse(Field.labels, message, fallback)
    }

    /// `appearance.classic.color`: `#RRGGBB`. Any other value takes the default colour.
    mutating func classicColor(_ value: JSONValue?) -> HexColor {
        let fallback = Appearance.defaults.classicColor
        guard let value, value != .null else { return fallback }
        if let color = Self.colour(value) { return color }
        let message = Self.colourMessage(Field.color, value, uses: "This run uses \(fallback.hex).")
        return refuse(Field.color, message, fallback)
    }

    /// `appearance.glass.tint`: `#RRGGBB`, or null for no tint. Any other value gives no tint.
    mutating func glassTint(_ value: JSONValue?) -> HexColor? {
        guard let value, value != .null else { return nil }
        if let color = Self.colour(value) { return color }
        let message = Self.colourMessage(Field.tint, value, uses: "This run uses no tint.")
        return refuse(Field.tint, message, nil)
    }

    /// `appearance.classic.opacity`: a number from 0.3 to 1. Any other value takes the default, 1.
    mutating func classicOpacity(_ value: JSONValue?) -> Double {
        let fallback = Appearance.defaults.classicOpacity
        guard let value, value != .null else { return fallback }
        let uses = "This run uses \(ReaderText.plain(fallback))."
        guard case .number(let number) = value else {
            let message = "\(ReaderText.subject(Field.opacity, value)) is not a number. \(uses)"
            return refuse(Field.opacity, message, fallback)
        }
        let range = Appearance.classicOpacityRange
        guard range.contains(number) else {
            let bounds = ReaderText.bounds(range.lowerBound, range.upperBound)
            let message = "\(Field.opacity) \(ReaderText.plain(number)) is outside \(bounds). \(uses)"
            return refuse(Field.opacity, message, fallback)
        }
        return number
    }

    /// `integrations`: an object, whose members are kept as they were read. Any other value is the empty
    /// default.
    mutating func integrations(_ value: JSONValue?) -> [String: JSONValue] {
        guard let value, value != .null else { return [:] }
        guard case .object(let members) = value else {
            let message = "\(Field.integrations) is not an object. This run uses the default."
            return refuse(Field.integrations, message, [:])
        }
        return members
    }

    /// The members of a colour text in the form `#RRGGBB`, or nil for any other value.
    private static func colour(_ value: JSONValue) -> HexColor? {
        guard case .string(let text) = value else { return nil }
        return HexColor(hex: text)
    }

    private static func colourMessage(_ field: String, _ value: JSONValue, uses: String) -> String {
        "\(ReaderText.subject(field, value)) is not a colour in the form #RRGGBB. \(uses)"
    }

    /// Records a warning for `field` and returns the value this run uses instead.
    private mutating func refuse<Value>(_ field: String, _ message: String, _ fallback: Value) -> Value {
        warn(field, message)
        return fallback
    }
}

/// The field names a warning uses, each written once.
private enum Field {
    static let barHeight = "bar.height"
    static let style = "appearance.style"
    static let labels = "appearance.labels"
    static let color = "appearance.classic.color"
    static let opacity = "appearance.classic.opacity"
    static let tint = "appearance.glass.tint"
    static let integrations = "integrations"
}
