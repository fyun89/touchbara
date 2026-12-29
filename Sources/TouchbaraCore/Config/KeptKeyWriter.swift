import Foundation

/// Writes the kept keys into the bytes a document was encoded to. A key the app writes always wins
/// over a kept key with the same name, so a kept key never replaces a value the app wrote. The kept keys go
/// at the top level, in `bar`, in `appearance`, and in `appearance.classic` and `appearance.glass`.
enum KeptKeyWriter {
    static func merge(_ kept: KeptKeys, into data: Data) throws -> Data {
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)
        guard case .object(var root) = decoded else {
            throw ConfigRuleError(
                message: "The document was not written as an object, so it was not written.")
        }
        add(kept.topLevel, to: &root)
        var bar = JSONValue.members(of: root["bar"])
        add(kept.bar, to: &bar)
        root["bar"] = .object(bar)
        var appearance = JSONValue.members(of: root["appearance"])
        add(kept.appearance, to: &appearance)
        var classic = JSONValue.members(of: appearance["classic"])
        add(kept.classic, to: &classic)
        appearance["classic"] = .object(classic)
        var glass = JSONValue.members(of: appearance["glass"])
        add(kept.glass, to: &glass)
        appearance["glass"] = .object(glass)
        root["appearance"] = .object(appearance)
        return try ConfigDocument.makeFileEncoder().encode(JSONValue.object(root))
    }

    /// Adds each kept key that `members` does not already have.
    private static func add(_ kept: [String: JSONValue], to members: inout [String: JSONValue]) {
        for (key, value) in kept where members[key] == nil {
            members[key] = value
        }
    }
}
