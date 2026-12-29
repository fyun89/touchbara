import CoreGraphics
import Foundation

/// Reads a version 2 file whose version is already known to be 2. The structure is read strictly and the
/// scalars and the unknown keys leniently. The result is a usable document with its warnings. A structural
/// problem, or a document that breaks a rule in ConfigDocument.ruleViolation, is thrown.
enum VersionTwoReader {
    /// The top-level keys this version uses. Any other key is kept and named.
    private static let topLevelKeys: Set<String> = [
        "version", "bar", "appearance", "groups", "unused", "integrations"
    ]
    private static let barKeys: Set<String> = [
        "height", "mainView", "secondaryGroup", "appMainViews", "appViewsTakeOver", "returnSeconds",
        "returnClicks", "fnHold"
    ]
    private static let appearanceKeys: Set<String> = ["style", "classic", "glass", "labels"]
    private static let classicKeys: Set<String> = ["color", "opacity"]
    private static let glassKeys: Set<String> = ["tint"]

    static func read(_ data: Data) throws -> ParsedConfig {
        let structure = try JSONDecoder().decode(StructuralFile.self, from: data)
        let sections = Sections(try JSONDecoder().decode([String: JSONValue].self, from: data))
        var reader = LenientReader()
        let values = readValues(sections, with: &reader)
        let kept = readKeptKeys(sections, with: &reader)
        reader.noteUnknownGroupKeys(groups: sections.top["groups"], unused: sections.top["unused"])
        let document = ConfigDocument(
            barHeight: values.barHeight, appearance: values.appearance, groups: structure.groups,
            unused: structure.unused, integrations: values.integrations, mainView: values.bar.mainView,
            secondaryGroup: values.bar.secondaryGroup, appMainViews: values.bar.appMainViews,
            appViewsTakeOver: values.bar.appViewsTakeOver, returnSeconds: values.bar.returnSeconds,
            returnClicks: values.bar.returnClicks, fnHold: values.bar.fnHold, kept: kept)
        // The same rules that encoded() applies, so a file is refused for the reason the writer would give.
        // They run before a repeated app button is skipped, so two items with one id still refuse the file.
        if let reason = document.ruleViolation {
            throw CodingHelpers.corrupted(reason, path: [])
        }
        // A later copy of an app button in a group is skipped, and each skipped copy gets its own warning.
        var usable = document
        usable.groups = reader.keepingFirstAppButtons(of: document.groups)
        return ParsedConfig(config: usable, warnings: reader.sortedWarnings)
    }

    /// The objects the reader looks inside. A missing section, or one of another kind, has no members (the
    /// structure was checked first).
    private struct Sections {
        let top: [String: JSONValue]
        let bar: [String: JSONValue]
        let appearance: [String: JSONValue]
        let classic: [String: JSONValue]
        let glass: [String: JSONValue]

        init(_ top: [String: JSONValue]) {
            self.top = top
            bar = JSONValue.members(of: top["bar"])
            appearance = JSONValue.members(of: top["appearance"])
            classic = JSONValue.members(of: appearance["classic"])
            glass = JSONValue.members(of: appearance["glass"])
        }
    }

    /// The values the app uses, each read leniently.
    private struct Values {
        let barHeight: CGFloat
        let appearance: Appearance
        let integrations: [String: JSONValue]
        let bar: BarValues
    }

    /// The seven `bar` fields beside the height.
    private struct BarValues {
        let mainView: GroupID?
        let secondaryGroup: GroupID?
        let appMainViews: [String: String]
        let appViewsTakeOver: Bool
        let returnSeconds: Int
        let returnClicks: ReturnClicks
        let fnHold: FnHoldChoice
    }

    private static func readValues(_ sections: Sections, with reader: inout LenientReader) -> Values {
        let appearance = Appearance(
            style: reader.style(sections.appearance["style"]),
            classicColor: reader.classicColor(sections.classic["color"]),
            classicOpacity: reader.classicOpacity(sections.classic["opacity"]),
            glassTint: reader.glassTint(sections.glass["tint"]),
            labels: reader.labels(sections.appearance["labels"]))
        return Values(
            barHeight: reader.barHeight(sections.bar["height"]),
            appearance: appearance,
            integrations: reader.integrations(sections.top["integrations"]),
            bar: readBarFields(sections.bar, with: &reader))
    }

    private static func readBarFields(
        _ bar: [String: JSONValue], with reader: inout LenientReader
    ) -> BarValues {
        BarValues(
            mainView: reader.mainView(bar["mainView"]),
            secondaryGroup: reader.secondaryGroup(bar["secondaryGroup"]),
            appMainViews: reader.appMainViews(bar["appMainViews"]),
            appViewsTakeOver: reader.appViewsTakeOver(bar["appViewsTakeOver"]),
            returnSeconds: reader.returnSeconds(bar["returnSeconds"]),
            returnClicks: reader.returnClicks(bar["returnClicks"]),
            fnHold: reader.fnHold(bar["fnHold"]))
    }

    /// The keys this version does not use, kept at each level and named in one warning each.
    private static func readKeptKeys(_ sections: Sections, with reader: inout LenientReader) -> KeptKeys {
        KeptKeys(
            topLevel: reader.keptKeys(sections.top, known: topLevelKeys, field: nil),
            bar: reader.keptKeys(sections.bar, known: barKeys, field: "bar"),
            appearance: reader.keptKeys(sections.appearance, known: appearanceKeys, field: "appearance"),
            classic: reader.keptKeys(sections.classic, known: classicKeys, field: "appearance.classic"),
            glass: reader.keptKeys(sections.glass, known: glassKeys, field: "appearance.glass"))
    }
}
