import CoreGraphics
import Foundation

/// The whole config file, version 2, as one model: the bar height, the appearance, the groups and the unused items.
/// `encoded()` is the one writer. It writes every section, with sorted keys, and reads its own bytes
/// back with `ConfigParser.parse`, which is the one reader.
public struct ConfigDocument: Equatable, Sendable {
    /// The version this app writes and reads. A file with a higher version is never used and never overwritten.
    public static let formatVersion = 2

    /// Allowed bar heights in points. A file's value outside the range warns and takes the default. A
    /// value set in code is clamped to the nearest end (`clampBarHeight`).
    public static let barHeightRange: ClosedRange<CGFloat> = 30...60
    /// The seconds the file allows for `bar.returnSeconds`.
    public static let returnSecondsChoices = [5, 7, 10, 30, 60]
    /// What `bar.appViewsTakeOver`, `bar.returnSeconds` and `bar.returnClicks` hold when the file names no value.
    public static let defaultAppViewsTakeOver = true
    public static let defaultReturnSeconds = 5
    public static let defaultReturnClicks = ReturnClicks.one
    public static let defaultBarHeight: CGFloat = 40
    /// What `bar.fnHold` holds when the file names none: Function Keys, the group that holding fn shows by default.
    public static let defaultFnHold = FnHoldChoice.group(PrebuiltGroups.functionKeys.id)

    /// The most characters of an echoed value that a message keeps.
    static let echoLimit = 40

    /// A new or set-aside file: the default height and appearance, the prebuilt groups and nothing unused.
    public static let defaults = ConfigDocument(groups: PrebuiltGroups.all)

    /// The bar height in points. It is clamped to 30 to 60 when the document is made (`clampBarHeight`).
    public private(set) var barHeight: CGFloat
    public var appearance: Appearance
    /// The groups in menu order. A file holds 1 to 16 of them. `ruleViolation` gives the reason a document is refused.
    public var groups: [BarGroup]
    /// Items removed and kept for later, shared by all groups. It may hold two items with one id.
    public var unused: [BarItem]
    /// The `integrations` section: an object whose members are read by the feature that owns them, and written
    /// back as they were read.
    public var integrations: [String: JSONValue]
    /// The group the bar opens as its main view. Nil when the file names none, and then the bar keeps the
    /// group it had selected.
    public var mainView: GroupID?
    /// The Secondary Group that Settings keeps while Default Group is a group, so that going back to App Group
    /// restores it. Nil when the file names none. The bar never reads it, and a value left over while app views
    /// take over the bar is kept until the next Default Group write.
    public var secondaryGroup: GroupID?
    /// The view each app opens from the bar, keyed by the bundle id of the app. Empty when no app is named.
    public var appMainViews: [String: String]
    /// True when the view of the app in front takes over the bar. True by default.
    public var appViewsTakeOver: Bool
    /// The seconds a return press waits before the bar acts. The file allows 5, 7, 10, 30 and 60, and the
    /// document starts at 5.
    public var returnSeconds: Int
    /// What the return key does on the bar. The file allows off, 1, 2 and timer, and 1 is the default.
    public var returnClicks: ReturnClicks
    /// What holding fn shows: a group, which fn shows while the bar has it, or the next group in the list. It is
    /// Function Keys when the file names none (`defaultFnHold`). `FnHoldChoice.effective` gives the bar's choice.
    public var fnHold: FnHoldChoice
    /// Keys of the file that this version does not use, written back on the next save. A document made in
    /// code has none.
    public let kept: KeptKeys

    public init(
        barHeight: CGFloat = ConfigDocument.defaultBarHeight,
        appearance: Appearance = Appearance.defaults,
        groups: [BarGroup],
        unused: [BarItem] = [],
        integrations: [String: JSONValue] = [:],
        mainView: GroupID? = nil,
        secondaryGroup: GroupID? = nil,
        appMainViews: [String: String] = [:],
        appViewsTakeOver: Bool = ConfigDocument.defaultAppViewsTakeOver,
        returnSeconds: Int = ConfigDocument.defaultReturnSeconds,
        returnClicks: ReturnClicks = ConfigDocument.defaultReturnClicks,
        fnHold: FnHoldChoice = ConfigDocument.defaultFnHold,
        kept: KeptKeys = .empty
    ) {
        self.barHeight = ConfigDocument.clampBarHeight(barHeight)
        self.appearance = appearance
        self.groups = groups
        self.unused = unused
        self.integrations = integrations
        self.mainView = mainView
        self.secondaryGroup = secondaryGroup
        self.appMainViews = appMainViews
        self.appViewsTakeOver = appViewsTakeOver
        self.returnSeconds = returnSeconds
        self.returnClicks = returnClicks
        self.fnHold = fnHold
        self.kept = kept
    }

    /// The items of the group `id`, or nil when the config has no group with that id.
    public func items(for id: GroupID) -> [BarItem]? {
        groups.first { $0.id == id }?.items
    }

    /// Every item of the config: each group's items in group order, then Hidden (`unused`). A rule that looks at every
    /// item reads this one list, so the free id of a new button and the pictures a save names cannot disagree.
    public var allItems: [BarItem] {
        groups.flatMap { items(for: $0.id) ?? [] } + unused
    }

    /// The items of every group except `group`, in group order. Both edit rules that read the other groups call
    /// this one function, so the rule is written once (`EditRules.isKept`, `EditInventory.offers`).
    func items(outside group: GroupID) -> [BarItem] {
        groups.filter { $0.id != group }.flatMap(\.items)
    }

    /// Puts `items` on the group `id`. A group the config does not have is left alone.
    mutating func setItems(_ items: [BarItem], for id: GroupID) {
        guard let index = groups.firstIndex(where: { $0.id == id }) else { return }
        let group = groups[index]
        groups[index] = BarGroup(
            id: group.id, name: group.name, symbol: group.symbol, items: items, app: group.app)
    }

    /// The document this running config becomes once Edit Bar has saved: the bar height of this config, and
    /// every other field of `saved`. The merge is a copy of `saved` with only the height changed, never a
    /// call to the init, so a field added to this type later is taken from `saved` with no change here.
    ///
    /// The height is the running one: the bar panel and the screen reservation were sized with it at launch,
    /// and Edit Bar does not change it. Every other field comes from `saved`, because Edit Bar starts its
    /// session from the config file as it is now, hand edits after launch included, and writes that file, so
    /// `saved` is what the file holds. The seven bar fields beside the height (`mainView`, `secondaryGroup`,
    /// `appMainViews`, `appViewsTakeOver`, `returnSeconds`, `returnClicks` and `fnHold`) are not edited by Edit
    /// Bar, so they pass through it unchanged, as the appearance, the integrations and the kept keys do.
    ///
    /// No clamp is needed: a document only ever holds a height `clampBarHeight` already put inside
    /// `barHeightRange`, and assigning it back keeps it there.
    public func adopting(_ saved: ConfigDocument) -> ConfigDocument {
        var merged = saved
        merged.barHeight = barHeight
        return merged
    }

    /// The height nearest to `height` inside `barHeightRange`.
    public static func clampBarHeight(_ height: CGFloat) -> CGFloat {
        min(max(height, barHeightRange.lowerBound), barHeightRange.upperBound)
    }

    /// The file bytes: every section, with sorted keys and pretty printing, so the same document gives the
    /// same bytes. The kept keys are written back in their sections. A document that breaks a rule in
    /// `ruleViolation` is refused with that reason. The bytes are then read back with
    /// `ConfigParser.parse`, so a document the reader would refuse for another reason, such as an openURL
    /// that names a script, is not written either. The error carries the reader's plain reason.
    public func encoded() throws -> Data {
        if let reason = ruleViolation {
            throw ConfigRuleError(message: reason)
        }
        let form = try Self.makeFileEncoder().encode(DocumentForm(document: self))
        let data = kept == .empty ? form : try KeptKeyWriter.merge(kept, into: form)
        switch ConfigParser.parse(data) {
        case .document, .warned:
            return data
        case .unusable(let message):
            throw ConfigRuleError(message: message)
        case .oldFormat:
            // Unreachable today: this writer always writes version 2, and the reader gives the old format only to
            // bytes with no version. The case is refused anyway, so a future change cannot write bytes that the
            // reader would call the old format.
            throw ConfigRuleError(
                message: "The document was read back as the old format, so it was not written.")
        }
    }

    /// The encoder every written file uses, so the same document always gives the same bytes.
    static func makeFileEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    /// The first rule this document breaks, worded as the reader words it, or nil when no rule here is
    /// broken. The reader reports this reason for a file, and encoded() refuses the document with it, so one
    /// list serves both.
    var ruleViolation: String? {
        Self.appearanceViolation(appearance) ?? Self.groupListViolation(groups)
    }

    /// The classic opacity must be inside its range.
    private static func appearanceViolation(_ appearance: Appearance) -> String? {
        let range = Appearance.classicOpacityRange
        guard range.contains(appearance.classicOpacity) else {
            let low = range.lowerBound
            let high = range.upperBound
            return "classic opacity must be from \(low) to \(high), got \(appearance.classicOpacity)"
        }
        return nil
    }

    /// Each group in order, then the ids and names across the list. The count is checked first.
    private static func groupListViolation(_ groups: [BarGroup]) -> String? {
        let countRange = GroupLimits.countRange
        guard countRange.contains(groups.count) else {
            let low = countRange.lowerBound
            let high = countRange.upperBound
            return "a config needs \(low) to \(high) groups, found \(groups.count)"
        }
        var ids: Set<GroupID> = []
        var names: Set<String> = []
        for group in groups {
            if let reason = groupViolation(group) {
                return reason
            }
            guard ids.insert(group.id).inserted else {
                return "two groups have the id '\(echoed(group.id.rawValue))'"
            }
            let name = trimmedName(group.name)
            guard names.insert(nameKey(group.name)).inserted else {
                return "two groups are named '\(echoed(name))'"
            }
        }
        return nil
    }

    /// One group: its name is 1 to 24 characters after trimming, and its item ids are unique.
    private static func groupViolation(_ group: BarGroup) -> String? {
        let nameRange = GroupLimits.nameLengthRange
        guard nameRange.contains(trimmedName(group.name).count) else {
            let low = nameRange.lowerBound
            let high = nameRange.upperBound
            return "a group name must be \(low) to \(high) characters"
        }
        var itemIDs: Set<String> = []
        for item in group.items {
            guard itemIDs.insert(item.id).inserted else {
                let owner = echoed(group.id.rawValue)
                return "group '\(owner)' has two items with the id '\(echoed(item.id))'"
            }
        }
        return nil
    }

    /// The name as the file keeps it: trimmed of spaces and line breaks.
    static func trimmedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The key two group names are compared by: trimmed and without case. One home for the reader and the
    /// name field.
    static func nameKey(_ name: String) -> String {
        trimmedName(name).lowercased()
    }

    /// Text echoed in a message: its first 40 characters, and "..." after them when it is longer.
    static func echoed(_ text: String) -> String {
        let head = text.prefix(echoLimit + 1)
        guard head.count > echoLimit else { return text }
        return String(head.prefix(echoLimit)) + "..."
    }
}

/// Keys of the file that this version does not use. They are kept as they were read and written back
/// on the next save, so a hand addition or a key from a newer minor change is not lost.
public struct KeptKeys: Equatable, Sendable {
    /// Unknown keys at the top level of the file.
    public var topLevel: [String: JSONValue]
    /// Unknown keys inside the `bar` section.
    public var bar: [String: JSONValue]
    /// Unknown keys inside the `appearance` section.
    public var appearance: [String: JSONValue]
    /// Unknown keys inside `appearance.classic`.
    public var classic: [String: JSONValue]
    /// Unknown keys inside `appearance.glass`.
    public var glass: [String: JSONValue]

    public init(
        topLevel: [String: JSONValue] = [:],
        bar: [String: JSONValue] = [:],
        appearance: [String: JSONValue] = [:],
        classic: [String: JSONValue] = [:],
        glass: [String: JSONValue] = [:]
    ) {
        self.topLevel = topLevel
        self.bar = bar
        self.appearance = appearance
        self.classic = classic
        self.glass = glass
    }

    /// No kept keys: a new document, and a file with only keys this version knows.
    public static let empty = KeptKeys()
}

/// The error `encoded()` throws for a document that breaks a rule in `ruleViolation`, or that the reader would refuse.
/// Its description is the reader's plain reason.
public struct ConfigRuleError: LocalizedError, Equatable, Sendable {
    /// The plain reason, as the reader gives it for the same document.
    public let message: String

    public var errorDescription: String? {
        message
    }
}

/// The top level keys of the file, each section in its file form. Only ConfigDocument writes through these.
private struct DocumentForm: Encodable {
    let document: ConfigDocument

    private enum Keys: String, CodingKey {
        case version
        case bar
        case appearance
        case groups
        case unused
        case integrations
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(ConfigDocument.formatVersion, forKey: .version)
        try container.encode(BarForm(document: document), forKey: .bar)
        try container.encode(AppearanceForm(appearance: document.appearance), forKey: .appearance)
        try container.encode(document.groups.map { GroupForm(group: $0) }, forKey: .groups)
        // Every save writes every section, so an empty `unused` is written too.
        try container.encode(document.unused, forKey: .unused)
        // The integrations members are written as they were read.
        try container.encode(document.integrations, forKey: .integrations)
    }
}

/// The appearance section. Every field is written, and a missing glass tint is written as null.
private struct AppearanceForm: Encodable {
    let appearance: Appearance

    private enum Keys: String, CodingKey {
        case style
        case classic
        case glass
        case labels
    }

    private enum ClassicKeys: String, CodingKey {
        case color
        case opacity
    }

    private enum GlassKeys: String, CodingKey {
        case tint
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(appearance.style.rawValue, forKey: .style)
        var classic = container.nestedContainer(keyedBy: ClassicKeys.self, forKey: .classic)
        try classic.encode(appearance.classicColor.hex, forKey: .color)
        try classic.encode(appearance.classicOpacity, forKey: .opacity)
        var glass = container.nestedContainer(keyedBy: GlassKeys.self, forKey: .glass)
        try glass.encode(appearance.glassTint?.hex, forKey: .tint)
        try container.encode(appearance.labels, forKey: .labels)
    }
}

/// One group in its file form: id, name, symbol, items and, for the copy of an app, the app.
private struct GroupForm: Encodable {
    let group: BarGroup

    private enum Keys: String, CodingKey {
        case id
        case name
        case symbol
        case items
        case app
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        try container.encode(group.id.rawValue, forKey: .id)
        try container.encode(group.name, forKey: .name)
        try container.encode(group.symbol, forKey: .symbol)
        try container.encode(group.items, forKey: .items)
        // A group with no app writes no key at all, not even null, so existing files keep their bytes.
        try container.encodeIfPresent(group.app, forKey: .app)
    }
}
