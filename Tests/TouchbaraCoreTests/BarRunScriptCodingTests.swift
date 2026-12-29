import Foundation
import Testing

@testable import TouchbaraCore

/// The `runScript` action in its file form. To the reader a script path is only text: a path that
/// is relative, empty or starts with `~` loads as it was written, and `ScriptRule` judges it later. The reader refuses
/// a `runScript` action only when its path is missing or is not text, as it refuses any action with a bad value.
@Suite("Run Script action JSON")
struct BarRunScriptCodingTests {
    /// The action every test writes down: an absolute path under the user's own folder.
    private static let deploy = BarAction.runScript(path: "/Users/me/bin/deploy.sh")

    /// Input: the action runScript with the path /Users/me/bin/deploy.sh. Expected: the text is an object with
    /// exactly two keys, `type` with the value runScript and `path`, and decoding that text gives the same action
    /// back. Why: the config holds this form, so a save must write back what the reader read, with no other keys.
    @Test("a runScript action is written as its type and path and reads back equal")
    func writesAndReadsBackTheFileForm() throws {
        let text = try encodeJSON(Self.deploy)
        let written = try decodeJSON(JSONValue.self, text)
        #expect(
            written == .object(["type": .string("runScript"), "path": .string("/Users/me/bin/deploy.sh")]))
        #expect(try decodeJSON(BarAction.self, text) == Self.deploy)
    }

    /// Input: the readable form {"type":"runScript","path":"/Users/me/bin/deploy.sh"}. Expected: the action
    /// runScript with that path. Why: this is the form a person writes by hand, and the reader takes it as written.
    @Test("a runScript action decodes from its readable form")
    func decodesTheReadableForm() throws {
        let json = #"{"type":"runScript","path":"/Users/me/bin/deploy.sh"}"#
        #expect(try decodeJSON(BarAction.self, json) == Self.deploy)
    }

    /// Input: the paths "deploy.sh" (relative), "" (empty) and "~/bin/deploy.sh" (home-relative). Expected: each
    /// decodes to runScript with that same text, and none is refused. Why: the reader keeps every text path, so a
    /// hand-edited item stays in the config and never runs, instead of refusing the whole file.
    @Test("a relative, empty or home-relative path loads as it was written")
    func keepsPathsThatAreNotAbsoluteOrAreEmpty() throws {
        for path in ["deploy.sh", "", "~/bin/deploy.sh"] {
            let json = #"{"type":"runScript","path":"\#(path)"}"#
            let action = try decodeJSON(BarAction.self, json)
            #expect(action == .runScript(path: path), "the path '\(path)' must load as it was written")
        }
    }

    /// Input: {"type":"runScript"}, a runScript action with no path key. Expected: the decode fails with a missing
    /// key error for `path`. Why: an action with no path has nothing to run, so the file is refused for a missing
    /// value, as it is for any action that lacks one.
    @Test("a runScript action without a path is refused and names the missing path key")
    func missingPathIsRefused() {
        do {
            _ = try decodeJSON(BarAction.self, #"{"type":"runScript"}"#)
            Issue.record("a runScript action with no path was read")
        } catch DecodingError.keyNotFound(let key, _) {
            #expect(key.stringValue == "path")
        } catch {
            Issue.record("a runScript action with no path failed with \(error), not with a missing path key")
        }
    }

    /// Input: {"type":"runScript","path":5}, a path that is a number. Expected: the decode fails with a type mismatch
    /// at the key `path`. Why: a path that is not text cannot name a file, so it is refused like any value of the
    /// wrong kind.
    @Test("a runScript action whose path is not text is refused at the path key")
    func nonTextPathIsRefused() {
        do {
            _ = try decodeJSON(BarAction.self, #"{"type":"runScript","path":5}"#)
            Issue.record("a runScript action with a numeric path was read")
        } catch DecodingError.typeMismatch(_, let context) {
            #expect(context.codingPath.last?.stringValue == "path")
        } catch {
            Issue.record("a numeric path failed with \(error), not with a type mismatch at the path key")
        }
    }
}
