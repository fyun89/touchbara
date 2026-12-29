import Foundation

/// The words a reader warning uses for a value: the value as the file gave it, and a number as a person
/// writes it.
enum ReaderText {
    /// The field and its value, such as `bar.height 'tall'` or `bar.height 100`. A list or an object is not
    /// shown, so the field stands alone.
    static func subject(_ field: String, _ value: JSONValue) -> String {
        guard let shown = shown(value) else { return field }
        return "\(field) \(shown)"
    }

    /// Two ends of a range as they are written, such as `30 to 60`.
    static func bounds(_ low: Double, _ high: Double) -> String {
        "\(plain(low)) to \(plain(high))"
    }

    /// A number as a person writes it: a whole number has no fraction (100, not 100.0).
    static func plain(_ number: Double) -> String {
        guard number == number.rounded(), abs(number) < 1e15 else { return String(number) }
        return String(Int(number))
    }

    /// The value as the file gave it: text in single quotes and cut as ConfigDocument echoes it, a
    /// number in its plain form, or true or false. Nil for a list or an object.
    private static func shown(_ value: JSONValue) -> String? {
        switch value {
        case .string(let text):
            return "'\(ConfigDocument.echoed(text))'"
        case .number(let number):
            return plain(number)
        case .bool(let flag):
            return flag ? "true" : "false"
        case .null:
            return "null"
        case .array, .object:
            return nil
        }
    }
}
