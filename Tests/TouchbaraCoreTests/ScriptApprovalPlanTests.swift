import Testing

@testable import TouchbaraCore

/// What Add or OK records as a script approval. Only a Run Script button records one, only for the file
/// the sheet shows, and only from facts that carry the hash of a file the bar could run. The switch does
/// not matter: a button saved while the switch is off is still approved.
@Suite("What Add or OK approves")
struct ScriptApprovalPlanTests {
    /// Input: a Run Script button and its file, with the hash read at Add or OK. Expected: the approval of that path
    /// with the hash, size and time of the facts. Why: this is the one record Add or OK
    /// writes for a script.
    @Test("a Run Script button approves its own file with the facts of the read")
    func approvesTheFileWithItsFacts() throws {
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let write = try #require(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: facts))
        #expect(write.path == ScriptFixtures.scriptPath)
        #expect(write.approval.sha256 == ScriptFixtures.goodHash)
        #expect(write.approval.size == ScriptFixtures.scriptSize)
        #expect(write.approval.modificationDate == ScriptFixtures.scriptModified)
    }

    /// Input: a file that is fine, for each of the other three kinds of button. Expected: no approval for any of
    /// them. Why: only a script is approved, so a web or app button never gets a script approval.
    @Test("no other kind of button records an approval")
    func otherKindsRecordNothing() {
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        for type in [ButtonType.openApp, .openWebsite, .sendShortcut] {
            #expect(ScriptApprovalPlan.write(for: type, path: ScriptFixtures.scriptPath, facts: facts) == nil)
        }
    }

    /// Input: an empty path, and a relative path, each with good facts. Expected: no approval. Why: only an absolute
    /// path the user chose can be approved.
    @Test("an empty or relative path records nothing")
    func emptyOrRelativePathRecordsNothing() {
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApprovalPlan.write(for: .runScript, path: "", facts: facts) == nil)
        #expect(ScriptApprovalPlan.write(for: .runScript, path: "deploy.sh", facts: facts) == nil)
    }

    /// Input: the facts of a draw, which carry no hash. Expected: no approval. Why: an approval holds a hash, so the
    /// read that makes it must have computed one.
    @Test("facts without a hash record nothing")
    func factsWithoutHashRecordNothing() {
        let facts = ScriptFixtures.facts(contentHash: nil)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: facts) == nil)
    }

    /// Input: a file that is missing, and one that is not executable, each with a hash. Expected: no approval for
    /// either. Why: a file is approved only in a state the bar could run it (fail closed).
    @Test("a missing or not executable file records nothing")
    func missingOrNotExecutableRecordsNothing() {
        let missing = ScriptFixtures.facts(exists: false, contentHash: ScriptFixtures.goodHash)
        let notExecutable = ScriptFixtures.facts(isExecutable: false, contentHash: ScriptFixtures.goodHash)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: missing) == nil)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: notExecutable)
                == nil)
    }

    /// Input: a file of exactly the 50 MB cap, and one byte more. Expected: the first is approved and the second is
    /// not. Why: the cap is the largest file a script may have, exactly as the rule checks it.
    @Test("the size cap is inclusive: the cap is approved and one byte more is not")
    func sizeCapBoundary() {
        let atCap = ScriptFixtures.facts(
            size: ScriptRule.maximumCheckedSize, contentHash: ScriptFixtures.goodHash)
        let overCap = ScriptFixtures.facts(
            size: ScriptRule.maximumCheckedSize + 1, contentHash: ScriptFixtures.goodHash)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: atCap) != nil)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: overCap) == nil)
    }

    /// Input: an AppleScript file by its name, by its #! line naming osascript, and by a link whose target is an
    /// AppleScript file. Expected: no approval for any of the three. Why: AppleScript is never run, so it is never
    /// approved.
    @Test("an AppleScript file records nothing, by name, by its first line or through a link")
    func appleScriptRecordsNothing() {
        let byName = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let byLine = ScriptFixtures.facts(
            firstLine: "#!/usr/bin/osascript", contentHash: ScriptFixtures.goodHash)
        let byLink = ScriptFixtures.facts(
            contentHash: ScriptFixtures.goodHash, resolvedPath: "/Users/me/Library/Scripts/Tidy.scpt")
        #expect(ScriptApprovalPlan.write(for: .runScript, path: "/scripts/tidy.scpt", facts: byName) == nil)
        #expect(
            ScriptApprovalPlan.write(for: .runScript, path: ScriptFixtures.scriptPath, facts: byLine) == nil)
        #expect(ScriptApprovalPlan.write(for: .runScript, path: "/scripts/link.sh", facts: byLink) == nil)
    }
}
