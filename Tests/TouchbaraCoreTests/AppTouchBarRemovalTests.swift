import Foundation
import Testing

@testable import TouchbaraCore

/// The App Touch Bar has no entry point: macOS 27 blocks its mirror with error 1000. Its BarMode case, the mirror and the
/// stream code stay in place, but no prebuilt group, edit inventory, config item or menu entry reaches it.
@Suite("App Touch Bar has no entry point")
struct AppTouchBarRemovalTests {
    @Test("neither default layer holds the touchbar button")
    func defaultLayersHaveNoAppTouchBarSwitch() {
        // Input: the function key group and the media keys group. Expected: no item in either has the id touchbar. Why:
        // the shipped bar has no App Touch Bar button. The action check went with `switchMode`,
        // which version 2 replaces with `switchGroup`, so a button can no longer name the App Touch Bar.
        for layer in [PrebuiltGroups.functionKeys.items, PrebuiltGroups.mediaKeys.items] {
            #expect(!layer.contains { $0.id == "touchbar" })
        }
    }

    @Test("the built-in definitions that the edit inventory offers include no App Touch Bar button")
    func builtInsHaveNoAppTouchBarSwitch() {
        // Input: the built-in definitions, which are the items of the prebuilt groups. Expected: none has the id touchbar.
        #expect(!EditRules.builtIns.contains { $0.id == "touchbar" })
    }

    @Test("the edit inventory offers no App Touch Bar button, even when the shown group does not hold one")
    func inventoryOffersNoAppTouchBarSwitch() {
        // Input: a config whose function key group has two buttons, and the default media keys group. Expected: the
        // inventory for the function key group has no item with the id touchbar. Why: the inventory offers the items of
        // the other groups, the unused items and the built-ins, and none of them is the App Touch Bar.
        let config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        let offers = EditInventory.offers(in: config, on: PrebuiltGroups.functionKeys.id)
        #expect(!offers.contains { $0.id == "touchbar" })
    }

    @Test("a file this app cannot use is left byte for byte, and nothing is written beside it")
    func loadLeavesTheFileAlone() throws {
        // Input: a version 2 file whose one item has the unknown type `carousel`. Expected: the load uses the
        // defaults with a message that names `carousel`, the file's bytes are the same after loading, and the folder
        // holds only that file. Why: an unusable file is never rewritten or set aside.
        try withTemporaryDirectory { directory in
            let file = directory.appending(path: "config.json")
            let group = ConfigFixtures.group(
                id: "media-keys", name: "Media Keys", items: #"[{"type":"carousel","id":"x"}]"#)
            let original = Data(#"{"version":2,"groups":[\#(group)]}"#.utf8)
            try original.write(to: file)
            guard case .invalid(let config, let message) = ConfigStore(fileURL: file).load() else {
                Issue.record("a file with an unknown item did not come back as invalid")
                return
            }
            #expect(config == ConfigDocument.defaults)
            #expect(message.contains("carousel"))
            #expect(try Data(contentsOf: file) == original)
            #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["config.json"])
        }
    }
}
