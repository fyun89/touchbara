import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// The script check on real files, in a temporary folder, with the approvals kept in in-memory preferences. Each test
/// reads the way the bar reads (a draw) and the way a press reads, as the app does.
@Suite("The script check on real files")
struct ScriptCheckEndToEndTests {
    /// Input: a script approved by a press, then edited to other contents of the same size, with its time put back
    /// to the approved one. Expected: runnable for a draw, changed for a press. Why: a draw compares size and time
    /// only, so this edit is missed there, and the press hashes the contents and refuses it.
    @Test("an edit that keeps the size and time is missed when drawing, and caught by a press")
    func sameSizeAndTimeEditIsCaughtByPress() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let stamp = wholeSecondNow()
            let script = try writeScript("#!/bin/sh\necho one\n", named: "deploy.sh", in: folder)
            try setModified(stamp, of: script)
            try approve(script, in: store)
            try overwrite(script, with: "#!/bin/sh\necho two\n")
            try setModified(stamp, of: script)
            let drawn = try scriptState(script, store: store, asPress: false)
            #expect(drawn == .runnable, "a draw sees the same size and time")
            let pressed = try scriptState(script, store: store, asPress: true)
            #expect(pressed == .changed, "a press reads the new contents and refuses them")
        }
    }

    /// Input: a script approved by a press, then a copy at another path with the same bytes and the same time (the
    /// original is the control). Expected: the original is runnable, the copy is not approved. Why: an approval is for
    /// one path, so a copy must be approved by its own path.
    @Test("a copy at another path with the same bytes and time is not approved")
    func copyAtAnotherPathIsNotApproved() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let stamp = wholeSecondNow()
            let script = try writeScript("#!/bin/sh\necho hi\n", named: "deploy.sh", in: folder)
            try setModified(stamp, of: script)
            try approve(script, in: store)
            let copy = try writeScript("#!/bin/sh\necho hi\n", named: "copy.sh", in: folder)
            try setModified(stamp, of: copy)
            let original = try scriptState(script, store: store, asPress: true)
            #expect(original == .runnable, "the control: the approved original runs")
            let copied = try scriptState(copy, store: store, asPress: true)
            #expect(copied == .notApproved, "the copy has no approval of its own")
        }
    }

    /// Input: a script approved by a press, then touched (its time one minute later, its bytes the same). Expected:
    /// changed for a draw and for a press; after a second approval, runnable. Why: a touched file is changed until the
    /// user approves it again, even when its contents did not change.
    @Test("a touched but unchanged script is changed until it is approved again")
    func touchedScriptNeedsApprovalAgain() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let stamp = wholeSecondNow()
            let script = try writeScript("#!/bin/sh\necho hi\n", named: "deploy.sh", in: folder)
            try setModified(stamp, of: script)
            try approve(script, in: store)
            try setModified(stamp.addingTimeInterval(60), of: script)
            let drawn = try scriptState(script, store: store, asPress: false)
            #expect(drawn == .changed, "a draw sees the new time")
            let pressed = try scriptState(script, store: store, asPress: true)
            #expect(pressed == .changed, "a press sees the new time although the bytes are the same")
            try approve(script, in: store)
            let approved = try scriptState(script, store: store, asPress: true)
            #expect(approved == .runnable, "after a second approval the script runs")
        }
    }

    /// Input: a file named "deploy" with no extension, whose first line is "#!/usr/bin/osascript", approved by a press.
    /// Expected: AppleScript on a press, although the file is approved. Why: the first line decides the file is
    /// AppleScript before the approval is looked at, so an approved AppleScript file never runs.
    @Test("a file whose first line names osascript is AppleScript, even when approved")
    func shebangAppleScriptIsRefusedFromItsFile() throws {
        try withTemporaryDirectory { folder in
            let store = UserDefaultsScriptApprovalStore(defaults: InMemoryScriptPreferences())
            store.scriptButtonsEnabled = true
            let script = try writeScript("#!/usr/bin/osascript\n", named: "deploy", in: folder)
            try approve(script, in: store)
            let pressed = try scriptState(script, store: store, asPress: true)
            #expect(pressed == .appleScript)
        }
    }
}
