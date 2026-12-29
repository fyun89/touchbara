import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The fixtures of the app tab tests: Chrome's copy in a session, plain configs of any group
/// count, and the outside write of a document. Every item and width comes from the presets or the edit
/// fixtures, never typed in.
enum EditAppTabFixtures {
    /// The width of every session of the app tab tests: wide enough for the copy and every edit they make.
    static let width: CGFloat = 1200
    /// The bundle id of Chrome, whose built-in view the app tab of these tests shows.
    static let chromeBundleID = "com.google.Chrome"
    /// The bytes the file held when each session started. Every outside write of these tests is over these
    /// bytes.
    static let entry = Data("the file when the session started".utf8)
    /// The measure of a builder button, as the replace tests use it.
    static let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)

    /// The Chrome preset, read from the presets and never retyped.
    static func chrome() throws -> AppPreset {
        try #require(AppPresets.preset(for: chromeBundleID), "Chrome ships a built-in view")
    }

    /// The group id `text`, which the test requires to be a valid id.
    static func groupID(_ text: String) throws -> GroupID {
        try #require(GroupID(text), "\(text) is a valid group id")
    }

    /// Chrome's app tab over `config`, at the width of these tests, with the copy shown.
    static func tab(over config: ConfigDocument) throws -> EditSession {
        try #require(EditSession(config: config, appPreset: chrome(), barWidth: width))
    }

    /// Chrome's app tab over the two fixture groups, the function-keys group and the media-keys group.
    static func chromeTab() throws -> EditSession {
        try tab(over: EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer()))
    }

    /// A config of `count` plain groups, "Group 1" and so on, each with two buttons so that a test can move
    /// one.
    static func plainConfig(groups count: Int) throws -> ConfigDocument {
        var groups: [BarGroup] = []
        for number in 1...count {
            let items = [EditFixtures.button("b\(number)-1"), EditFixtures.button("b\(number)-2")]
            groups.append(BarGroup(id: try groupID("group-\(number)"), name: "Group \(number)", items: items))
        }
        return ConfigDocument(barHeight: 40, groups: groups, unused: [])
    }

    /// Chrome's app tab over `count` plain groups.
    static func plainTab(groups count: Int) throws -> EditSession {
        try tab(over: plainConfig(groups: count))
    }

    /// The id of the first item on the shown group of `session`.
    static func firstItemID(_ session: EditSession) throws -> String {
        try #require(session.items.first?.id)
    }

    /// The write that leaves `document` in the file, over the bytes the sessions here started from.
    static func write(_ document: ConfigDocument) -> ConfigWriteEvent {
        ConfigWriteEvent(document: document, data: Data("written".utf8), previousData: entry)
    }
}
