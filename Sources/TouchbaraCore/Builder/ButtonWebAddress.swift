import Foundation

/// The web address a builder target becomes. A typed address with no scheme gets https,
/// and only an http or https address with a host is kept. Every other scheme, such as file, javascript or
/// mailto, is refused.
public enum ButtonWebAddress {
    /// The address the text names, or nil when the text names no http or https address with a host.
    public static func url(from text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = hasExplicitScheme(trimmed) ? trimmed : "https://" + trimmed
        guard let url = URL(string: candidate), let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https", let host = url.host, !host.isEmpty
        else { return nil }
        return url
    }

    /// True when the text starts with a scheme. Letters, digits, "+", "-" or "." before a colon make a
    /// scheme, unless a digit follows the colon, which makes a host with a port, such as example.com:8443. A
    /// colon with nothing after it is a scheme too, so it is refused rather than read as a host.
    private static func hasExplicitScheme(_ text: String) -> Bool {
        guard let colon = text.firstIndex(of: ":"), colon != text.startIndex else { return false }
        let scheme = text[..<colon]
        guard let first = scheme.first, first.isASCII, first.isLetter, scheme.allSatisfy(isSchemeCharacter)
        else {
            return false
        }
        let next = text.index(after: colon)
        return next == text.endIndex || !text[next].isNumber
    }

    private static func isSchemeCharacter(_ character: Character) -> Bool {
        character.isASCII && (character.isLetter || character.isNumber || "+-.".contains(character))
    }
}
