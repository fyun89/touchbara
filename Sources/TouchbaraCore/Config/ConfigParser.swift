import CoreGraphics
import Foundation

/// The outcome of reading a config file.
public enum ConfigParseResult: Equatable, Sendable {
    /// A usable version 2 file with no warning.
    case document(ConfigDocument)
    /// A usable version 2 file whose reading raised warnings. Each bad value has its default in the document.
    case warned(ParsedConfig)
    /// A version 1 file. The store sets it aside as config.v1.json.bak; it is never read as version 2.
    case oldFormat
    /// A file that is not used and is never overwritten. The message is the plain reason.
    case unusable(message: String)
}

/// A usable file and the warnings its reading raised. `warnings` is empty for a file with no problem.
public struct ParsedConfig: Equatable, Sendable {
    /// The document the app uses. A bad value has its default in it.
    public let config: ConfigDocument
    /// The problems found while reading, sorted by field and then by message.
    public let warnings: [ConfigWarning]

    public init(config: ConfigDocument, warnings: [ConfigWarning]) {
        self.config = config
        self.warnings = warnings
    }
}

/// The one reader of the config file. A structural problem makes the file unusable and leaves it untouched:
/// broken JSON, a missing, unknown or higher version, an unknown item type or action, duplicate ids, a bad
/// group name and no usable group. A bad scalar warns and takes its default for this run, and an unknown key
/// is kept. A later copy of an app button in a group is skipped with a warning, so a group keeps the first
/// copy.
/// The old format is found from its keys alone, so setting it aside never needs its groups to parse.
public enum ConfigParser {
    /// The reason given for a file from a newer version, which the notice names as its own issue.
    static let newerVersionReason = "This config file is from a newer Touchbara."

    /// The version 1 keys. A file with no version and none of them is not the old format.
    private static let versionOneKeys: Set<String> = ["barHeight", "functionKeys", "controls", "unused"]

    /// Reads the bytes of a config file. The version is read first, so a newer file is reported as newer.
    public static func parse(_ data: Data) -> ConfigParseResult {
        let head: FileHead
        do {
            head = try JSONDecoder().decode(FileHead.self, from: data)
        } catch {
            return .unusable(message: "The file is not a JSON object.")
        }
        switch head.version {
        case .absent:
            return isOldFormat(keys: head.keys) ? .oldFormat : .unusable(message: "missing version")
        case .whole(ConfigDocument.formatVersion):
            return readVersionTwo(data)
        case .whole(let number) where number > ConfigDocument.formatVersion:
            return .unusable(message: newerVersionReason)
        case .whole, .notWhole:
            return .unusable(message: "This config file has a version Touchbara does not read.")
        }
    }

    /// The old format has no version and no groups key, and at least one version 1 key.
    private static func isOldFormat(keys: Set<String>) -> Bool {
        !keys.contains("groups") && !keys.isDisjoint(with: versionOneKeys)
    }

    /// Reads a version 2 file. A structural error carries the plain reason, which the menu shows. A file with
    /// warnings is usable: its warnings come with it, and its bad values have their defaults.
    private static func readVersionTwo(_ data: Data) -> ConfigParseResult {
        do {
            let parsed = try VersionTwoReader.read(data)
            return parsed.warnings.isEmpty ? .document(parsed.config) : .warned(parsed)
        } catch {
            return .unusable(message: CodingHelpers.message(for: error))
        }
    }
}

/// A key of any name, for reading the key names of an object.
private struct KeyName: CodingKey {
    let stringValue: String
    let intValue: Int? = nil

    init(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}

/// What the top of a file says about its version. A value that is present but is not a whole number is `notWhole`.
private enum HeadVersion: Equatable {
    case absent
    case whole(Int)
    case notWhole
}

/// The version and the key names at the top of a file, read without reading any section.
private struct FileHead: Decodable {
    let version: HeadVersion
    let keys: Set<String>

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: KeyName.self)
        keys = Set(container.allKeys.map(\.stringValue))
        version = Self.readVersion(container)
    }

    private static func readVersion(_ container: KeyedDecodingContainer<KeyName>) -> HeadVersion {
        let key = KeyName(stringValue: "version")
        guard container.contains(key) else { return .absent }
        guard let number = try? container.decode(Int.self, forKey: key) else { return .notWhole }
        return .whole(number)
    }
}
