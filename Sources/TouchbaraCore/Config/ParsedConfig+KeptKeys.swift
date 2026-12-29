/// A read of the config file as the answer to one question the config owner asks before it writes a file
/// over one an edit session edited: does writing it back lose nothing?
extension ParsedConfig {
    /// True when every warning of the read only names a key this version keeps and nothing else:
    /// writing the config back loses nothing and overwrites no bad value.
    ///
    /// The two lists compared are the fields of the warnings and the fields of the kept keys, both sorted,
    /// so a file with no warning and no kept key answers true, and so does a file whose warnings are exactly
    /// its kept keys. A bad scalar answers false even when its field is spelled like a kept key's field:
    /// there two warnings name one field that only one key is kept under, and the next write would replace
    /// the bad value with its default. A key inside a group or an item answers false too, since the reader
    /// does not keep it and the next write drops it.
    var warnsOnlyOfKeptKeys: Bool {
        keptKeyFields == warnings.map(\.field).sorted()
    }

    /// The field each kept key is named by, sorted, built the way the reader names the warning of a kept key.
    /// Only the five sections the reader keeps keys in are looked at, so a key inside a group or an item,
    /// which it does not keep, is not among them.
    private var keptKeyFields: [String] {
        let kept = config.kept
        let sections: [(String, [String: JSONValue])] = [
            ("bar", kept.bar), ("appearance", kept.appearance), ("appearance.classic", kept.classic),
            ("appearance.glass", kept.glass)
        ]
        var fields = kept.topLevel.keys.map { Self.keptKeyField(section: nil, key: $0) }
        for (section, keys) in sections {
            fields += keys.keys.map { Self.keptKeyField(section: section, key: $0) }
        }
        return fields.sorted()
    }

    /// The field a warning of a kept key carries, built as the reader builds it: the key cut to what a
    /// message keeps, after the name of the section that holds it. A top level key carries no section,
    /// so its field is its own name.
    private static func keptKeyField(section: String?, key: String) -> String {
        let shown = ConfigDocument.echoed(key)
        guard let section else { return shown }
        return "\(section).\(shown)"
    }
}
