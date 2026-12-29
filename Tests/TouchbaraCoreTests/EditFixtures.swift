import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Items and configs shared by the edit session tests. Button widths are fixed where a test checks
/// exact positions. Those positions come from the real LayoutEngine with BarMargins (gap 6, edge
/// inset 14), and each test that relies on them says so.
enum EditFixtures {
    /// The bar width at which the default function-key row fills the bar exactly, so nothing is dropped.
    /// The row has 13 buttons of 60 points and 13 gaps of 6 (12 between the buttons and one before the group
    /// switch), plus the 148 point group switch. The two 14 point insets add 28: 780 + 78 + 148 + 28 = 1034.
    static let fullFunctionKeysWidth: CGFloat = 1034

    /// A button with a fixed width that presses key code 0.
    static func button(_ id: String, width: CGFloat = 100, title: String = "") -> BarItem {
        BarItem(
            id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: title, width: .fixed(width))
    }

    /// A spacer with the given id.
    static func spacer(_ id: String) -> BarItem {
        BarItem(id: id, kind: .spacer)
    }

    /// The same item with an explicit width, as a saved config can hold it. Identity ignores the width, so the copy is
    /// still the item it was made from.
    static func withWidth(_ item: BarItem, _ width: CGFloat) -> BarItem {
        BarItem(id: item.id, kind: item.kind, title: item.title, symbol: item.symbol, width: .fixed(width))
    }

    /// The prebuilt function-key items with the item `id` given an explicit width of `width` points.
    static func defaultFunctionKeys(widening id: String, to width: CGFloat) -> [BarItem] {
        PrebuiltGroups.functionKeys.items.map { $0.id == id ? withWidth($0, width) : $0 }
    }

    /// Two 100-point buttons. At width 400 nothing is dropped, once the implicit 148 point group switch is counted.
    static func twoButtonLayer() -> [BarItem] {
        [button("a"), button("b")]
    }

    /// Four 100-point buttons. At width 328 the group switch leaves room for one button, so three are dropped.
    static func fourButtonLayer() -> [BarItem] {
        [button("a"), button("b"), button("c"), button("d")]
    }

    /// The prebuilt function-key items with its F5 replaced by a stored definition titled "Lock".
    static func functionKeysWithLockF5() -> [BarItem] {
        var layer = PrebuiltGroups.functionKeys.items
        if let index = layer.firstIndex(where: { $0.id == "f5" }) {
            layer[index] = BarItem(
                id: "f5", kind: .button(.keystroke(keyCode: 96, modifiers: [])), title: "Lock")
        }
        return layer
    }

    /// A config with two groups. `functionKeys` holds the items of function-keys, and `controls` holds the items of
    /// media-keys (the name the old Controls layer had). Both groups keep the prebuilt names and icons. The unused list
    /// is empty unless a test passes items, and the bar is 40 points unless a test passes another height.
    static func config(
        functionKeys: [BarItem], controls: [BarItem] = PrebuiltGroups.mediaKeys.items, unused: [BarItem] = [],
        barHeight: CGFloat = 40
    ) -> ConfigDocument {
        let groups = [
            group(PrebuiltGroups.functionKeys, items: functionKeys),
            group(PrebuiltGroups.mediaKeys, items: controls)
        ]
        return ConfigDocument(barHeight: barHeight, groups: groups, unused: unused)
    }

    /// The prebuilt group `prebuilt`, with the items `items` in place of its own.
    private static func group(_ prebuilt: BarGroup, items: [BarItem]) -> BarGroup {
        BarGroup(id: prebuilt.id, name: prebuilt.name, symbol: prebuilt.symbol, items: items)
    }

    /// Starts a session on the function-key group by default. The test fails, and does not crash, when the session
    /// cannot be made.
    static func session(
        _ config: ConfigDocument, layer: GroupID = PrebuiltGroups.functionKeys.id, width: CGFloat
    ) throws -> EditSession {
        try #require(EditSession(config: config, layer: layer, barWidth: width))
    }

    /// How many items the real LayoutEngine drops from a group at `width`, with the real margins. The group
    /// switch is counted, because the default switch width applies, as in every fit check of a bar with
    /// two or more groups.
    static func droppedCount(_ items: [BarItem], width: CGFloat) -> Int {
        LayoutEngine.layout(
            items, width: width, gap: BarMargins.gap, edgeInset: BarMargins.edgeInset
        ).dropped
    }
}

/// The error a read raises when a test makes reads fail.
struct ReadRefused: Error {}

/// An in-memory config file store. It records each successful write in order and refuses writes to any
/// file name in `failingFileNames`, so the save rule can be tested without a disk.
final class FakeConfigFiles: ConfigFileAccess, @unchecked Sendable {
    struct Write: Equatable {
        let url: URL
        let data: Data
    }

    var files: [URL: Data]
    var failingFileNames: Set<String> = []
    /// When true, every read throws, as an unreadable folder would.
    var failsReads = false
    /// File names whose reads throw, as an unreadable file would. Other files read normally.
    var failingReadNames: Set<String> = []
    private(set) var writes: [Write] = []

    init(files: [URL: Data] = [:]) {
        self.files = files
    }

    func read(_ url: URL) throws -> Data? {
        if failsReads || failingReadNames.contains(url.lastPathComponent) {
            throw ReadRefused()
        }
        return files[url]
    }

    func write(_ data: Data, to url: URL) throws {
        if failingFileNames.contains(url.lastPathComponent) {
            throw FakeError.saveRefused
        }
        files[url] = data
        writes.append(Write(url: url, data: data))
    }
}
