import Foundation

/// The parts of a version 2 file that are read strictly. Each section must have the right shape, and the
/// groups and the unused items are read as written, so an error in them makes the file unusable. The scalars
/// are read by LenientReader instead.
struct StructuralFile: Decodable {
    /// The groups of the file, or the prebuilt groups when the file has no groups key.
    let groups: [BarGroup]
    /// The items removed and kept for later.
    let unused: [BarItem]

    private enum Keys: String, CodingKey {
        case bar
        case appearance
        case groups
        case unused
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        // Each section must be an object. Its values are read by LenientReader.
        _ = try container.decodeIfPresent([String: JSONValue].self, forKey: .bar)
        _ = try container.decodeIfPresent(AppearanceShape.self, forKey: .appearance)
        unused = try container.decodeIfPresent([BarItem].self, forKey: .unused) ?? []
        groups = try Self.readGroups(container)
    }

    /// The groups as written. A missing groups key gives the prebuilt groups. The rules on the groups are
    /// checked on the built document by ConfigDocument.ruleViolation.
    private static func readGroups(_ container: KeyedDecodingContainer<Keys>) throws -> [BarGroup] {
        guard let sections = try container.decodeIfPresent([GroupSection].self, forKey: .groups) else {
            return PrebuiltGroups.all
        }
        return try sections.map { try $0.makeGroup() }
    }
}

/// The shape of the appearance section: an object whose `classic` and `glass` sections are objects too. Their
/// values are read by LenientReader.
private struct AppearanceShape: Decodable {
    let classic: [String: JSONValue]?
    let glass: [String: JSONValue]?
}

/// One group as written. `makeGroup()` reads the id syntax and trims the name. The other rules are
/// ConfigDocument's. Each item is read by BarItem's own decoder, which also refuses the version 1 mode switch
/// (BarAction).
private struct GroupSection: Decodable {
    let id: String
    let name: String
    let symbol: String?
    let items: [BarItem]?
    /// The bundle id of the app this group is the copy of. Nil when the file names none.
    let app: String?

    func makeGroup() throws -> BarGroup {
        guard let groupID = GroupID(id) else {
            let shape = "lowercase words joined by hyphens"
            let message = "'\(ConfigDocument.echoed(id))' is not a valid group id: \(shape)"
            throw CodingHelpers.corrupted(message, path: [])
        }
        return BarGroup(
            id: groupID, name: ConfigDocument.trimmedName(name),
            symbol: symbol ?? BarGroup.defaultSymbol, items: items ?? [], app: app)
    }
}
