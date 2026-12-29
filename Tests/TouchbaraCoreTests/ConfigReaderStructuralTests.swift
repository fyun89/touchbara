import Foundation
import Testing

@testable import TouchbaraCore

/// A structural error makes a file unusable and untouched. It is never turned into a warning and
/// a default, because the next save would then delete the user's groups or items.
@Suite("Config file reader: structural errors stay unusable and untouched (version 2)")
struct ConfigReaderStructuralTests {
    /// One group with no items, as JSON text.
    private static let coding = #"{"id":"coding","name":"Coding","items":[]}"#
    /// Seventeen groups with distinct ids, one more than the most a file may hold.
    private static let seventeenGroups = (1...17).map {
        #"{"id":"group-\#($0)","name":"Group \#($0)","items":[]}"#
    }.joined(separator: ",")
    /// A name of 25 characters, one more than the longest a group may have.
    private static let longName = String(repeating: "a", count: 25)
    private static let spacer = #"{"type":"spacer","id":"gap"}"#
    private static let unknownAction = #"{"type":"button","id":"jump","action":{"type":"teleport"}}"#
    private static let switchMode =
        #"{"type":"button","id":"mode","action":{"type":"switchMode","mode":"controls"}}"#

    /// A version 2 file with the group list `groups`, given as JSON text.
    private static func file(groups: String) -> String {
        #"{"version":2,"groups":[\#(groups)]}"#
    }

    /// A version 2 file whose only group, `coding`, holds the items `items`, given as JSON text.
    private static func file(items: String) -> String {
        file(groups: #"{"id":"coding","name":"Coding","items":[\#(items)]}"#)
    }

    /// Each file that must stay unusable, with the reason it is a structural error: a broken
    /// document, a version that is missing or not read, a group list that breaks a rule, an item
    /// or action this app does not know, or a section of the wrong shape.
    static let structuralErrors: [(name: String, json: String)] = [
        ("broken JSON", "not json"),
        ("a top level array", "[]"),
        ("no version", #"{"groups":[\#(coding)]}"#),
        ("a newer version", #"{"version":3,"groups":[\#(coding)]}"#),
        ("a version this app does not read", #"{"version":0,"groups":[\#(coding)]}"#),
        ("a version that is text", #"{"version":"2","groups":[\#(coding)]}"#),
        ("no groups", #"{"version":2,"groups":[]}"#),
        ("seventeen groups", file(groups: seventeenGroups)),
        ("two groups with one id", file(groups: "\(coding),\(coding)")),
        ("a name of 25 characters", file(groups: #"{"id":"coding","name":"\#(longName)","items":[]}"#)),
        ("an empty name", file(groups: #"{"id":"coding","name":"","items":[]}"#)),
        ("a group id outside the syntax", file(groups: #"{"id":"Coding","name":"Coding","items":[]}"#)),
        ("two items with one id", file(items: "\(spacer),\(spacer)")),
        ("an unknown item type", file(items: #"{"type":"gizmo","id":"x"}"#)),
        ("an unknown action", file(items: unknownAction)),
        ("a switchMode action", file(items: switchMode)),
        ("groups that is not a list", #"{"version":2,"groups":"coding"}"#),
        ("a symbol that is not text", file(groups: #"{"id":"coding","name":"C","symbol":5,"items":[]}"#)),
        ("a bar section that is not an object", #"{"version":2,"bar":40}"#),
        ("an appearance section that is not an object", #"{"version":2,"appearance":"classic"}"#),
        ("a bad height next to no groups", #"{"version":2,"bar":{"height":"tall"},"groups":[]}"#)
    ]

    /// Input: each file in `structuralErrors`. Expected: unusable, never a usable file with a
    /// warning. Why: each one is a structural error that stays unusable and untouched.
    @Test("each structural error is unusable, not warned and defaulted")
    func structuralErrorsAreUnusable() {
        for (name, json) in Self.structuralErrors {
            #expect(WarningFixtures.isUnusable(json), "\(name)")
        }
    }

    /// Input: `{"barHeight":40,"functionKeys":[],"controls":[]}`. Expected: the old format, as
    /// before. Why: the old format is set aside by the startup flow and is never read as version 2.
    @Test("a version 1 file is the old format, as before")
    func oldFormatIsUnchanged() {
        let json = #"{"barHeight":40,"functionKeys":[],"controls":[]}"#
        #expect(ConfigParser.parse(Data(json.utf8)) == .oldFormat)
    }

    /// Input: a file with no version, and a file from a newer version. Expected: the reasons the
    /// reader has always given. Why: the plain reasons are part of the menu text, so they stay the same.
    @Test("the missing version and newer version reasons are unchanged")
    func versionReasonsAreUnchanged() {
        let missing = #"{"groups":[\#(Self.coding)]}"#
        let newerReason = "This config file is from a newer Touchbara."
        #expect(WarningFixtures.read(missing) == .unusable(message: "missing version"))
        #expect(WarningFixtures.read(#"{"version":3}"#) == .unusable(message: newerReason))
    }
}
