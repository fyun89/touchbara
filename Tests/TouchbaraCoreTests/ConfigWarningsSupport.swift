import Foundation
import Testing

@testable import TouchbaraCore

/// Helpers for the config tests: JSON text read by the one reader, and the warnings of a
/// usable file.
enum WarningFixtures {
    /// Reads `json` as the bytes of a config file.
    static func read(_ json: String) -> ConfigParseResult {
        ConfigParser.parse(Data(json.utf8))
    }

    /// The usable file that `json` reads as, with its warnings (none for a file with no problem),
    /// or nil for an unusable file and for the old format.
    static func parsed(_ json: String) -> ParsedConfig? {
        parsedFile(Data(json.utf8))
    }

    /// The usable file that `bytes` holds, with its warnings, or nil for an unusable file and for
    /// the old format.
    static func parsedFile(_ bytes: Data) -> ParsedConfig? {
        switch ConfigParser.parse(bytes) {
        case .document(let config):
            return ParsedConfig(config: config, warnings: [])
        case .warned(let parsed):
            return parsed
        case .oldFormat, .unusable:
            return nil
        }
    }

    /// True when `json` reads as an unusable file, whatever its reason is.
    static func isUnusable(_ json: String) -> Bool {
        guard case .unusable = read(json) else { return false }
        return true
    }

    /// The fields of `warnings`, sorted, so that a test does not depend on the order the reader
    /// finds them in.
    static func sortedFields(_ warnings: [ConfigWarning]) -> [String] {
        warnings.map(\.field).sorted()
    }

    /// The messages of `warnings`, sorted, for the same reason as `sortedFields`.
    static func sortedMessages(_ warnings: [ConfigWarning]) -> [String] {
        warnings.map(\.message).sorted()
    }
}
