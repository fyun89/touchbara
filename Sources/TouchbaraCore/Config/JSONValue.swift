/// Any JSON value, read from the file so that a key this version does not use is written back as
/// it was read. The members of `integrations` are kept in the same form.
public enum JSONValue: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])
}

/// The Codable form: each kind is read and written as its JSON text. A number is always a `Double`, and a
/// `true` is never read as a number, because the Bool is tried first.
extension JSONValue: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let flag = try? container.decode(Bool.self) {
            self = .bool(flag)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let text = try? container.decode(String.self) {
            self = .string(text)
        } else if let items = try? container.decode([JSONValue].self) {
            self = .array(items)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null:
            try container.encodeNil()
        case .bool(let flag):
            try container.encode(flag)
        case .number(let number):
            try container.encode(number)
        case .string(let text):
            try container.encode(text)
        case .array(let items):
            try container.encode(items)
        case .object(let members):
            try container.encode(members)
        }
    }
}

extension JSONValue {
    /// The members of `value` when it is an object. A missing value, null, or any other kind gives no
    /// members, because the structure of a section is checked before its values are read.
    static func members(of value: JSONValue?) -> [String: JSONValue] {
        guard case .object(let members)? = value else { return [:] }
        return members
    }
}
