import Foundation

/// Shared helpers for the hand-written JSON forms, so every error says what is wrong and where.
enum CodingHelpers {
    /// A decoding error that carries a readable message and the path of the bad value.
    static func corrupted(_ message: String, path: [CodingKey]) -> DecodingError {
        DecodingError.dataCorrupted(DecodingError.Context(codingPath: path, debugDescription: message))
    }

    /// Reads a raw name into an enum, failing with a message that names the bad value.
    static func named<T: RawRepresentable>(
        _ type: T.Type, _ raw: String, what: String, path: [CodingKey]
    ) throws -> T where T.RawValue == String {
        guard let value = T(rawValue: raw) else {
            let message = "unknown \(what) '\(ConfigDocument.echoed(raw))'"
            throw corrupted(message, path: path)
        }
        return value
    }

    /// Reads the keys of a keystroke from `container`: the `keyCode` number, which must fit 16 bits, and the
    /// `modifiers` names, which may be absent and then mean none. A keystroke button and a keystroke step read their
    /// keys this way, so the two file forms cannot drift apart.
    static func keystroke<Key: CodingKey>(
        _ container: KeyedDecodingContainer<Key>, keyCode codeKey: Key, modifiers modifiersKey: Key
    ) throws -> (keyCode: UInt16, modifiers: Set<KeyModifier>) {
        let code = try container.decode(Int.self, forKey: codeKey)
        guard let keyCode = UInt16(exactly: code) else {
            let message = "keyCode must be 0 to 65535, got \(code)"
            throw corrupted(message, path: container.codingPath)
        }
        let names = try container.decodeIfPresent([String].self, forKey: modifiersKey) ?? []
        let modifiers = try names.map { name in
            try named(KeyModifier.self, name, what: "modifier", path: container.codingPath)
        }
        return (keyCode, Set(modifiers))
    }

    /// The text to show for an error: the decoder's own message when there is one.
    static func message(for error: Error) -> String {
        guard let decoding = error as? DecodingError else {
            return error.localizedDescription
        }
        switch decoding {
        case .dataCorrupted(let context), .typeMismatch(_, let context), .valueNotFound(_, let context):
            return context.debugDescription
        case .keyNotFound(let key, let context):
            return "missing key '\(key.stringValue)'. \(context.debugDescription)"
        @unknown default:
            return "\(error)"
        }
    }
}
