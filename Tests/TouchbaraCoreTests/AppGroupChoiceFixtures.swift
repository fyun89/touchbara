import Testing

@testable import TouchbaraCore

/// The groups, buttons and documents the group-choice tests share: a copy of Chrome that holds one of Chrome's
/// own buttons, a button that presses from anywhere, and the ordinary groups of a new file. This file holds no
/// test, and it uses only rules that already exist, so the skip and writer tests compile against the code before
/// the rule.
enum AppGroupChoiceFixtures {
    /// The bundle id of Chrome, whose copy in these tests holds a button that presses for Chrome.
    static let chromeID = BarViewsFixtures.chromeID
    /// The bundle id of Safari, the app that a copy of Chrome may not be pinned for.
    static let safariID = BarViewsFixtures.safariID
    /// The group id of the prebuilt function-keys group, an ordinary group.
    static let functionKeys = PrebuiltGroups.functionKeys.id
    /// The group id of the prebuilt media-keys group, an ordinary group.
    static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The first button of Chrome's preset that presses for Chrome. It works only while Chrome is in front.
    ///
    /// - Returns: a press button of the Chrome preset, which has a press target.
    static func chromeButton() throws -> BarItem {
        let preset = try BarViewsFixtures.preset(chromeID)
        let button = preset.items.first(where: { AppCopy.pressTarget(for: $0) != nil })
        return try #require(button, "Chrome's preset has a button that presses for Chrome")
    }

    /// An app command button. It acts on its app from anywhere, so it has no press target.
    static let appCommand = BarItem(
        id: "herdr-split", kind: .button(.appCommand(button: "app.herdr.split-right")))

    /// A key button of the user's own, whose id no preset holds, so it has no press target.
    static let customButton = BarItem(
        id: "my-own", kind: .button(.keystroke(keyCode: 33, modifiers: [.command])))

    /// A group of the file with the id `id`, the name `name`, the items `items` and the app mark `app`.
    ///
    /// - Parameters:
    ///   - id: the group id text, which is a valid id in every test.
    ///   - name: the name of the group.
    ///   - items: the items of the group, in bar order.
    ///   - app: the bundle id the group is marked for, or nil for an ordinary group.
    /// - Returns: the group.
    static func group(_ id: String, name: String, items: [BarItem] = [], app: String? = nil) -> BarGroup {
        BarGroup(id: GroupID(id)!, name: name, items: items, app: app)
    }

    /// The copy of Chrome: a group named "Chrome", marked for Chrome, holding `items`.
    ///
    /// - Parameter items: the items the copy holds.
    /// - Returns: the copy of Chrome.
    static func chromeCopy(_ items: [BarItem]) -> BarGroup {
        group("chrome-copy", name: "Chrome", items: items, app: chromeID)
    }

    /// The groups of a file that starts with `copy`, then media keys, then function keys. The copy is the first
    /// group, and the first group the bar may show is media keys.
    ///
    /// - Parameter copy: the group that comes first.
    /// - Returns: the three groups in file order.
    static func copyFirst(_ copy: BarGroup) -> [BarGroup] {
        [copy, PrebuiltGroups.mediaKeys, PrebuiltGroups.functionKeys]
    }
}
