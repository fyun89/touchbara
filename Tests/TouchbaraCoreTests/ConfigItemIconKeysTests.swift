import Foundation
import Testing

@testable import TouchbaraCore

/// The icon keys and the script action in a whole config file: which keys a file may hold without a warning, what a
/// refused key costs, and that an old file reads and writes back unchanged.
@Suite("Icon and script keys in a config file")
struct ConfigItemIconKeysTests {
    /// A version 2 file with one group, "coding", that holds `items`, written as JSON text.
    private static func file(items: String) -> String {
        #"{"version":2,"unused":[],"groups":[{"id":"coding","name":"Coding","items":[\#(items)]}]}"#
    }

    /// Input: a script button with the symbol "terminal", the colour #FF0000, the picture button-deploy-1a2b3c4d.png
    /// and the script /Users/me/bin/deploy.sh. Expected: the file loads with no warning, and the group holds exactly
    /// the item with that colour, that picture and that script. Why: every key a builder file writes is known, so a
    /// file the builder saved loads without a warning.
    @Test("a script button with a colour and a picture loads with no warning")
    func scriptButtonWithColourAndPictureLoadsCleanly() throws {
        let head =
            ##"{"type":"button","id":"deploy","title":"Deploy","symbol":"terminal","symbolColor":"#FF0000","##
        let tail =
            #""image":{"file":"button-deploy-1a2b3c4d.png"},"#
            + #""action":{"type":"runScript","path":"/Users/me/bin/deploy.sh"}}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: head + tail)))
        #expect(parsed.warnings.isEmpty)
        let group = try #require(GroupID("coding"))
        let expected = BarItem(
            id: "deploy", kind: .button(.runScript(path: "/Users/me/bin/deploy.sh")), title: "Deploy",
            symbol: "terminal", symbolColor: HexColor(red: 0xFF, green: 0x00, blue: 0x00),
            image: .picture("button-deploy-1a2b3c4d.png"))
        #expect(parsed.config.items(for: group) == [expected])
    }

    /// Input: a script action with an extra key, "extra", beside its type and path. Expected: one warning, for the
    /// groups, and no key kept. Why: the runScript action has its own fixed keys, so the unknown key is named and
    /// dropped on the next save, as it is for every other action.
    @Test("an unknown key inside a runScript action is named and not kept")
    func unknownRunScriptKeyIsNamed() throws {
        let action = #"{"type":"runScript","path":"/Users/me/bin/deploy.sh","extra":1}"#
        let item = #"{"type":"button","id":"deploy","action":\#(action)}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: item)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        #expect(parsed.config.kept == .empty)
    }

    /// Input: a button whose picture object holds a key, "future", beside its file. Expected: one warning, for the
    /// groups, and no key kept. Why: the picture object has one known key, so a key that a newer build adds to it is
    /// named and dropped on the next save, as an unknown item key is.
    @Test("an unknown key inside the image object is named and not kept")
    func unknownImageKeyIsNamed() throws {
        let head = ##"{"type":"button","id":"deploy","image":{"file":"a.png","future":1},"##
        let tail = #""action":{"type":"keystroke","keyCode":0}}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: head + tail)))
        #expect(WarningFixtures.sortedFields(parsed.warnings) == ["groups"])
        #expect(parsed.config.kept == .empty)
    }

    /// Input: a symbol button with the symbol "safari" and the colour #FFFFFF, in a file of its own. Expected: no
    /// warning. Why: symbolColor is a known item key, so a file written with a colour is not reported as holding keys
    /// this version does not know.
    @Test("a symbol colour is a known item key and gives no warning")
    func symbolColourIsAKnownKey() throws {
        let head = ##"{"type":"button","id":"safari","symbol":"safari","symbolColor":"#FFFFFF","##
        let tail = #""action":{"type":"keystroke","keyCode":0}}"#
        let parsed = try #require(WarningFixtures.parsed(Self.file(items: head + tail)))
        #expect(parsed.warnings.isEmpty)
    }

    /// Input: the prebuilt defaults as an old file, which holds no colour, no picture and no script. Expected: the
    /// file loads with no warning, the text holds no symbolColor and no image key, and reading the file again and
    /// writing it gives the same bytes. Why: an old file must read and save unchanged, so the new keys cost nothing
    /// until a user picks a colour or a picture. This is a guard: it passes before the new code and must keep passing.
    @Test("an old file reads with no warning and writes back to the same bytes")
    func oldFileWritesBackUnchanged() throws {
        let old = try ConfigDocument.defaults.encoded()
        let text = try #require(String(data: old, encoding: .utf8))
        #expect(text.contains("symbolColor") == false)
        #expect(text.contains(#""image""#) == false)
        let parsed = try #require(WarningFixtures.parsedFile(old))
        #expect(parsed.warnings.isEmpty)
        #expect(try parsed.config.encoded() == old)
    }
}
