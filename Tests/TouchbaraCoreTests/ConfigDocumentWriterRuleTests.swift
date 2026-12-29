import Foundation
import Testing

@testable import TouchbaraCore

@Suite("The writer refuses what the reader refuses, and writes the appearance in full")
struct ConfigDocumentWriterRuleTests {
    /// The refusal `encoded()` gives `document`, or nil when it writes it. Only a ConfigRuleError is returned, so any
    /// other outcome reads as nil, and the expectation that uses it fails.
    static func ruleError(_ document: ConfigDocument) -> ConfigRuleError? {
        do {
            _ = try document.encoded()
            return nil
        } catch let error as ConfigRuleError {
            return error
        } catch {
            return nil
        }
    }

    /// A one-group document, named Coding, whose only item is `item`.
    static func document(holding item: BarItem) -> ConfigDocument {
        ConfigDocument(groups: [BarGroup(id: GroupID("coding")!, name: "Coding", items: [item])])
    }

    /// Input: the defaults, which have no unused items. Expected: the written file has an `unused` key holding an
    /// empty array. Why: every save writes every section, so an empty list is written too.
    @Test("the defaults write an empty unused list")
    func emptyUnusedListIsWritten() throws {
        let data = try ConfigDocument.defaults.encoded()
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let unused = try #require(object["unused"] as? [Any])
        #expect(unused.isEmpty)
    }

    /// Input: a glass style with the tint #FF8800, a classic colour #1E90FF at opacity 0.5 with labels off, and a
    /// function-keys group that ends with a switchGroup button to media-keys. Expected: the written bytes read back as
    /// the same document. Why: every appearance field comes back as written, the classic branch that is not in use
    /// included, and the switchGroup button comes back as an item.
    @Test("a glass tint, a classic colour and opacity, labels off and a switch button survive a round trip")
    func appearanceAndSwitchRoundTrip() throws {
        let appearance = Appearance(
            style: .glass, classicColor: HexColor(red: 30, green: 144, blue: 255), classicOpacity: 0.5,
            glassTint: HexColor(red: 255, green: 136, blue: 0), labels: false)
        let switchToMedia = BarItem(
            id: "to-media", kind: .button(.switchGroup(GroupID("media-keys")!)), title: "Media")
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: "Function Keys", symbol: "keyboard",
            items: PrebuiltGroups.functionKeys.items + [switchToMedia])
        let document = ConfigDocument(
            appearance: appearance, groups: [functionKeys, PrebuiltGroups.mediaKeys])
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: one button that opens `install.sh`, which the reader refuses as a script. Expected: `encoded()` throws a
    /// ConfigRuleError whose message is the reader's reason. Why: the writer never writes a file the reader would
    /// refuse, so a save cannot leave a config that the app cannot read back.
    @Test("a document that opens a script is refused by the writer with the reader's reason")
    func scriptOpenURLIsRefusedByTheWriter() {
        let script = URL(string: "file:///Applications/install.sh")!
        let run = BarItem(id: "install", kind: .button(.openURL(script)), title: "Install")
        let message = Self.ruleError(Self.document(holding: run))?.message
        #expect(message == "openURL cannot open a script: 'file:///Applications/install.sh'")
    }

    /// Input: one button with a fixed width of -10 points. Expected: `encoded()` throws a ConfigRuleError whose message
    /// is the reader's reason, which names the negative width. Why: the reader refuses a negative width, so the writer
    /// refuses it as well.
    @Test("a document with a negative fixed width is refused by the writer with the reader's reason")
    func negativeWidthIsRefusedByTheWriter() {
        let gap = BarItem(
            id: "gap", kind: .button(.keystroke(keyCode: 0, modifiers: [])), width: .fixed(-10))
        let message = Self.ruleError(Self.document(holding: gap))?.message
        #expect(message == "width must not be negative, got -10.0")
    }

    /// Input: one button that presses the Escape key, in a one-group document. Expected: `encoded()` writes the bytes,
    /// and they read back as the same document. Why: a clean document is not refused by the read-back check.
    @Test("a clean document is written and reads back as the same document")
    func cleanDocumentIsWritten() throws {
        let escape = BarItem(
            id: "escape", kind: .button(.keystroke(keyCode: 53, modifiers: [])), title: "Esc")
        let document = Self.document(holding: escape)
        let data = try document.encoded()
        #expect(ConfigParser.parse(data) == .document(document))
    }

    /// Input: a version 2 file whose one button has the action switchMode, once in a group and once in unused.
    /// Expected: unusable both times, with the reason "a button uses switchMode, which version 2 replaces with
    /// switchGroup", the text of BarAction.switchModeReason. Why: version 2 replaces the mode switch with switchGroup,
    /// so a file that still has one is refused, and the reason names its replacement.
    @Test("a switchMode button makes a version 2 file unusable, with the reason that names switchGroup")
    func switchModeButtonIsUnusableWithItsReason() {
        let mode = #"{"type":"button","id":"mode","action":{"type":"switchMode","mode":"controls"}}"#
        let reason = "a button uses switchMode, which version 2 replaces with switchGroup"
        let inGroup = ConfigFixtures.readGroups(ConfigFixtures.group(items: "[\(mode)]"))
        #expect(inGroup == .unusable(message: reason))
        let inUnused = ConfigFixtures.parse(#"{"version":2,"unused":[\#(mode)]}"#)
        #expect(inUnused == .unusable(message: reason))
    }
}
