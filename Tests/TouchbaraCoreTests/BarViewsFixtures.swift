import Testing

@testable import TouchbaraCore

/// The ids, documents and helpers the bar view tests share: the bundle ids of the apps with a preset and of
/// the apps without one, the prebuilt and the three-group documents, and one document built from the bar
/// fields a test varies. This file holds no test.
enum BarViewsFixtures {
    /// The bundle id of Chrome, the app with a preset that most of these tests put in front.
    static let chromeID = "com.google.Chrome"
    /// The bundle id of Safari, the second app with a preset.
    static let safariID = "com.apple.Safari"
    /// The bundle id of Herdr, an app with a preset whose last three entries type a word.
    static let herdrID = "dev.herdr.app"
    /// The bundle id of Rex, an app with a preset of its own.
    static let rexID = "com.superlogical.rex"
    /// The bundle id of Finder, an app with no preset.
    static let finderID = "com.apple.finder"
    /// The bundle id of Mail, another app with no preset.
    static let mailID = "com.apple.mail"

    /// The group id of the prebuilt function-keys group, the first group of a new file.
    static let functionKeys = PrebuiltGroups.functionKeys.id
    /// The group id of the prebuilt media-keys group, the second group of a new file.
    static let mediaKeys = PrebuiltGroups.mediaKeys.id

    /// The group id of `text`, or a loud failure that names it, so a typo in a test id cannot pass as nil.
    static func groupID(_ text: String) throws -> GroupID {
        try #require(GroupID(text), "'\(text)' is not a group id")
    }

    /// The preset of the app `bundleID`, or a loud failure that names it when no preset belongs to that app.
    static func preset(_ bundleID: String) throws -> AppPreset {
        try #require(AppPresets.preset(for: bundleID), "'\(bundleID)' has no preset")
    }

    /// A document of the two prebuilt groups in menu order, which is what a new file holds.
    static let twoGroups = ConfigDocument(groups: PrebuiltGroups.all)

    /// A document of the two prebuilt groups with media keys first, so its first group is not function keys.
    static let mediaFirst = ConfigDocument(groups: [PrebuiltGroups.mediaKeys, PrebuiltGroups.functionKeys])

    /// The third group of `threeGroups`: the prebuilt media-keys items under a new id and name, since a
    /// config may hold up to sixteen groups.
    static func codingGroup() throws -> BarGroup {
        BarGroup(
            id: try groupID("coding"), name: "Coding", symbol: PrebuiltGroups.mediaKeys.symbol,
            items: PrebuiltGroups.mediaKeys.items)
    }

    /// A document of three groups: function keys, media keys and the coding group, in that order.
    static func threeGroups() throws -> ConfigDocument {
        ConfigDocument(groups: PrebuiltGroups.all + [try codingGroup()])
    }

    /// A document with the given groups and bar fields. The defaults are those of a new file: the prebuilt
    /// groups, no main view, no app pins and take-over on.
    static func document(
        groups: [BarGroup] = PrebuiltGroups.all, mainView: GroupID? = nil,
        appMainViews: [String: String] = [:], takeOver: Bool = true
    ) -> ConfigDocument {
        ConfigDocument(
            groups: groups, mainView: mainView, appMainViews: appMainViews, appViewsTakeOver: takeOver)
    }
}
