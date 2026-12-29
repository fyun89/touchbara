import Foundation
import Testing

@testable import TouchbaraCore

/// Edge cases the script rules must refuse or accept with no loophole: the name of the file a link leads to, an
/// approval made only from a read that can run and fits the cap, a `#!` line with a tab, a capital letter, a carriage
/// return or a NUL byte, and a path with a NUL byte (fail closed).
@Suite("Edge cases of the script rules")
struct ScriptRuleEdgeCaseTests {
    /// Input: the link "/links/deploy.sh", approved at its own path, leads to "/scripts/deploy.scpt" (control: to
    /// "/scripts/deploy.sh"). Expected: AppleScript for the first, runnable for the control. Why: a link must not
    /// hide an AppleScript file behind a shell name.
    @Test("a link is judged by the name of the file it leads to, as well as by its own name")
    func linkTargetNameIsJudged() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: "/links/deploy.sh")
        let applescript = ScriptFixtures.facts(resolvedPath: "/scripts/deploy.scpt")
        let refused = ScriptFixtures.state(applescript, approvals: approvals, path: "/links/deploy.sh")
        #expect(refused == .appleScript)
        let shell = ScriptFixtures.facts(resolvedPath: "/scripts/deploy.sh")
        let runs = ScriptFixtures.state(shell, approvals: approvals, path: "/links/deploy.sh")
        #expect(runs == .runnable, "the control: a link to a shell script runs")
    }

    /// Input: a file that is not executable, with its hash (control: the same file executable). Expected: no
    /// approval for the first, an approval for the control. Why: a file that cannot run is never approved, so an
    /// approval never says more than the bar can run (fail closed).
    @Test("a file that is not executable is never approved")
    func notExecutableIsNeverApproved() {
        let plain = ScriptFixtures.facts(isExecutable: false, contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: plain) == nil)
        let runnable = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: runnable) != nil, "the control: an executable file is approved")
    }

    /// Input: a file one byte over the cap, with its hash (control: a file of exactly the cap, with its hash).
    /// Expected: no approval for the first, an approval for the control. Why: a file over the cap is never checked,
    /// so no approval can be made for it.
    @Test("a file over the cap is never approved")
    func overTheCapIsNeverApproved() {
        let cap = ScriptRule.maximumCheckedSize
        let over = ScriptFixtures.facts(size: cap + 1, contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: over) == nil)
        let atCap = ScriptFixtures.facts(size: cap, contentHash: ScriptFixtures.goodHash)
        #expect(ScriptApproval(approving: atCap) != nil, "the control: a file at the cap is approved")
    }

    /// Input: "#!/usr/bin/env" then a tab then "osascript", "#!/usr/bin/OSASCRIPT", "#!/usr/bin/osascript" then a
    /// carriage return, and "#!/usr/bin/osascript" with trailing spaces. Expected: AppleScript for each (control: a
    /// shell line is not AppleScript). Why: the spacing, the letter case and the carriage return of a `#!` line never
    /// hide osascript (fail closed).
    @Test(
        "a #! line with a tab, a capital letter, a carriage return or trailing spaces still names osascript",
        arguments: [
            "#!/usr/bin/env\tosascript", "#!/usr/bin/OSASCRIPT", "#!/usr/bin/osascript\r",
            "#!/usr/bin/osascript   "
        ])
    func shebangVariantsAreRefused(line: String) {
        #expect(ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: line))
        #expect(ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: "#!/bin/sh") == false)
    }

    /// Input: "#!/usr/bin/osascript" then a NUL byte and " x" (control: "#!/bin/sh" then the same NUL and " x").
    /// Expected: AppleScript for the first, and not for the control. Why: a NUL byte can end the interpreter name for
    /// the system, so the name before it must count too (fail closed).
    @Test("a NUL byte after the osascript name still ends that name, so the file is AppleScript")
    func nulByteAfterTheNameIsStillAppleScript() {
        let line = "#!/usr/bin/osascript\u{0} x"
        #expect(ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: line))
        let control = "#!/bin/sh\u{0} x"
        #expect(ScriptRule.isAppleScript(path: "/scripts/deploy", firstLine: control) == false)
    }

    /// Input: the path "/scripts/deploy.scpt" followed by a NUL byte and ".sh", approved, with a shell script's facts
    /// (control: "/scripts/deploy.sh" approved the same way). Expected: the NUL path is an invalid path, and the
    /// control is runnable. Why: the system reads a path only up to a NUL byte, so this path would run
    /// "deploy.scpt" while its end looks like a shell script; it is refused as not valid (fail closed).
    @Test("a path with a NUL byte is an invalid path, whatever its start names")
    func pathWithNulByteIsInvalid() {
        let approvals = InMemoryScriptApprovalStore()
        let nulPath = "/scripts/deploy.scpt\u{0}.sh"
        approvals.setApproval(ScriptFixtures.approval(), forPath: nulPath)
        let shell = ScriptFixtures.facts()
        #expect(ScriptFixtures.state(shell, approvals: approvals, path: nulPath) == .invalidPath)
        approvals.setApproval(ScriptFixtures.approval(), forPath: "/scripts/deploy.sh")
        let control = ScriptFixtures.state(shell, approvals: approvals, path: "/scripts/deploy.sh")
        #expect(control == .runnable, "the control: a path without a NUL byte runs")
    }
}
