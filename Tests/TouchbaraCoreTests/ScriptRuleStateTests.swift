import Foundation
import Testing

@testable import TouchbaraCore

/// One script that fails a check: the path it is read at, its facts, the approval for that path (nil for none),
/// and the state it must give with the switch on.
private struct ScriptFault {
    let path: String
    let facts: ScriptFileFacts
    let approval: ScriptApproval?
    let state: ScriptState
}

/// The state a script button is in: each state on its own, and the
/// order in which the checks run. Every refusal test also passes a control, the same script without the
/// fault, so a rule that always refuses cannot pass.
@Suite("The state of a script button")
struct ScriptRuleStateTests {
    /// Input: an approved, present script with the switch off, and the same script with the switch on
    /// (control). Expected: off with the switch off, runnable with it on. Why: script buttons are off until
    /// the user turns them on in Settings, and a config file cannot turn them on.
    @Test("with the switch off, even an approved script is off")
    func switchOffIsOff() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let facts = ScriptFixtures.facts(contentHash: ScriptFixtures.goodHash)
        let control = ScriptFixtures.state(facts, approvals: approvals)
        #expect(control == .runnable, "the control must be runnable")
        #expect(ScriptFixtures.state(facts, approvals: approvals, enabled: false) == .off)
    }

    /// Input: seven scripts that each fail one check: missing, a relative path, an AppleScript name, not
    /// executable, over the cap, no approval, and changed since its approval. The approved ones carry the
    /// fixture approval for their path. Each is read with the switch on and then off. Expected: each gives its
    /// own state with the switch on, and off with the switch off. Why: the switch is checked first, so a script
    /// the user has not allowed reports off, not the fault that would also stop it.
    @Test("with the switch off, every refused script is off, whatever its fault")
    func switchOffBeatsEveryFault() {
        let approved = ScriptFixtures.approval()
        let faults = [
            ScriptFault(
                path: ScriptFixtures.scriptPath, facts: ScriptFixtures.facts(exists: false),
                approval: approved, state: .missing),
            ScriptFault(path: "deploy.sh", facts: ScriptFixtures.facts(), approval: nil, state: .invalidPath),
            ScriptFault(
                path: "/scripts/deploy.scpt", facts: ScriptFixtures.facts(), approval: approved,
                state: .appleScript),
            ScriptFault(
                path: ScriptFixtures.scriptPath, facts: ScriptFixtures.facts(isExecutable: false),
                approval: approved, state: .notExecutable),
            ScriptFault(
                path: ScriptFixtures.scriptPath,
                facts: ScriptFixtures.facts(size: ScriptRule.maximumCheckedSize + 1), approval: nil,
                state: .tooLarge),
            ScriptFault(
                path: ScriptFixtures.scriptPath, facts: ScriptFixtures.facts(), approval: nil,
                state: .notApproved),
            ScriptFault(
                path: ScriptFixtures.scriptPath,
                facts: ScriptFixtures.facts(size: ScriptFixtures.scriptSize + 1), approval: approved,
                state: .changed)
        ]
        for fault in faults {
            let store = InMemoryScriptApprovalStore()
            if let approval = fault.approval {
                store.setApproval(approval, forPath: fault.path)
            }
            let withSwitchOn = ScriptFixtures.state(fault.facts, approvals: store, path: fault.path)
            let withSwitchOff = ScriptFixtures.state(
                fault.facts, approvals: store, path: fault.path, enabled: false)
            #expect(withSwitchOn == fault.state, "with the switch on, '\(fault.path)' must be \(fault.state)")
            #expect(withSwitchOff == .off, "with the switch off, '\(fault.path)' must be off")
        }
    }

    /// Input: a missing file at the empty path, at a relative path, at a path that starts with `~`, and at a
    /// relative `.scpt` path (an AppleScript name that is not absolute), then the absolute fixture path with the
    /// same missing file (control). Expected: invalid path for the four, missing for the control. Why: a path
    /// that is not absolute is never a file the bar can check, so it is refused before the file is looked at,
    /// and before its AppleScript name is read.
    @Test("an empty, relative or ~ path is an invalid path, refused before the file is looked at")
    func invalidPathIsCheckedFirst() {
        let store = InMemoryScriptApprovalStore()
        let missing = ScriptFixtures.facts(exists: false)
        let control = ScriptFixtures.state(missing, approvals: store)
        #expect(control == .missing, "the control must be missing")
        for path in ["", "deploy.sh", "~/bin/deploy.sh", "deploy.scpt"] {
            let state = ScriptFixtures.state(missing, approvals: store, path: path)
            #expect(state == .invalidPath, "'\(path)' must be an invalid path")
        }
    }

    /// Input: the fixture script missing, with an approval for its path. Expected: missing. Control: the same
    /// approval with the file present is runnable. Why: a missing script cannot run, even one the user
    /// approved, and the bar says that it is not where it was.
    @Test("a missing script is missing, even when it was approved")
    func missingScriptIsMissing() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let control = ScriptFixtures.state(ScriptFixtures.facts(), approvals: approvals)
        #expect(control == .runnable, "the control must be runnable")
        let missing = ScriptFixtures.state(ScriptFixtures.facts(exists: false), approvals: approvals)
        #expect(missing == .missing)
    }

    /// Input: the fixture script with its executable bit off and an approval for its path. Expected: not
    /// executable. Control: the same script with the bit on is runnable. Why: a file that cannot be run is
    /// refused, even when approved.
    @Test("a script without its executable bit is not executable, even when approved")
    func notExecutableIsRefused() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let control = ScriptFixtures.state(ScriptFixtures.facts(), approvals: approvals)
        #expect(control == .runnable, "the control must be runnable")
        let plain = ScriptFixtures.state(ScriptFixtures.facts(isExecutable: false), approvals: approvals)
        #expect(plain == .notExecutable)
    }

    /// Input: the fixture script present and executable, with no approval for its path. Expected: not
    /// approved. Control: the same script with an approval is runnable. Why: a config file that names a
    /// script gives it no approval until the user opens the button and presses OK.
    @Test("a script with no approval for its path is not approved")
    func noApprovalIsNotApproved() {
        let empty = InMemoryScriptApprovalStore()
        let approved = InMemoryScriptApprovalStore()
        approved.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let control = ScriptFixtures.state(ScriptFixtures.facts(), approvals: approved)
        #expect(control == .runnable, "the control must be runnable")
        #expect(ScriptFixtures.state(ScriptFixtures.facts(), approvals: empty) == .notApproved)
    }

    /// Input: an approval of the fixture size and time, then the same script one byte bigger, then with its
    /// time one second later, then as approved (control). Expected: changed, changed, runnable. Why: a size
    /// or time that differs from the approval means the file changed after it was approved, so it is refused
    /// without a hash.
    @Test("a script whose size or time differs from its approval is changed")
    func sizeOrTimeChangeIsChanged() {
        let approvals = InMemoryScriptApprovalStore()
        approvals.setApproval(ScriptFixtures.approval(), forPath: ScriptFixtures.scriptPath)
        let bigger = ScriptFixtures.facts(size: ScriptFixtures.scriptSize + 1)
        let later = ScriptFixtures.facts(modified: ScriptFixtures.scriptModified.addingTimeInterval(1))
        #expect(ScriptFixtures.state(bigger, approvals: approvals) == .changed)
        #expect(ScriptFixtures.state(later, approvals: approvals) == .changed)
        let control = ScriptFixtures.state(ScriptFixtures.facts(), approvals: approvals)
        #expect(control == .runnable, "the control must be runnable")
    }

    /// Input: a missing file that is also not executable, and a present file that is not executable
    /// (control). Expected: missing, then not executable. Why: the check that the file is there comes before
    /// the executable bit.
    @Test("missing is reported before not executable")
    func missingBeatsNotExecutable() {
        let store = InMemoryScriptApprovalStore()
        let both = ScriptFixtures.facts(exists: false, isExecutable: false)
        #expect(ScriptFixtures.state(both, approvals: store) == .missing)
        let present = ScriptFixtures.facts(isExecutable: false)
        #expect(ScriptFixtures.state(present, approvals: store) == .notExecutable)
    }

    /// Input: a missing `.scpt` file, then a missing `.sh` file (control). Expected: AppleScript, then
    /// missing. Why: the name says the file is AppleScript, so it is refused without a look at the disk.
    @Test("an AppleScript name is reported before missing")
    func appleScriptNameBeatsMissing() {
        let store = InMemoryScriptApprovalStore()
        let missing = ScriptFixtures.facts(exists: false)
        let applescript = ScriptFixtures.state(missing, approvals: store, path: "/scripts/deploy.scpt")
        #expect(applescript == .appleScript)
        let shell = ScriptFixtures.state(missing, approvals: store, path: "/scripts/deploy.sh")
        #expect(shell == .missing, "the control must be missing")
    }

    /// Input: a present, not executable `.scpt` file, then the same file named `.sh` (control). Expected:
    /// AppleScript, then not executable. Why: an AppleScript name is refused before the executable bit is
    /// checked.
    @Test("an AppleScript name is reported before not executable")
    func appleScriptNameBeatsNotExecutable() {
        let store = InMemoryScriptApprovalStore()
        let plain = ScriptFixtures.facts(isExecutable: false)
        let applescript = ScriptFixtures.state(plain, approvals: store, path: "/scripts/deploy.scpt")
        #expect(applescript == .appleScript)
        let shell = ScriptFixtures.state(plain, approvals: store, path: "/scripts/deploy.sh")
        #expect(shell == .notExecutable, "the control must be not executable")
    }

    /// Input: an executable file with no extension whose first line is `#!/usr/bin/osascript` and no
    /// approval, then the same file with `#!/bin/sh` (control). Expected: AppleScript, then not approved.
    /// Why: a first line that runs the file under osascript is refused before the approval is looked at.
    @Test("an AppleScript first line is reported before not approved")
    func appleScriptLineBeatsNotApproved() {
        let store = InMemoryScriptApprovalStore()
        let osascript = ScriptFixtures.facts(firstLine: "#!/usr/bin/osascript")
        let refused = ScriptFixtures.state(osascript, approvals: store, path: "/scripts/deploy")
        #expect(refused == .appleScript)
        let shell = ScriptFixtures.facts(firstLine: "#!/bin/sh")
        let control = ScriptFixtures.state(shell, approvals: store, path: "/scripts/deploy")
        #expect(control == .notApproved, "the control must be not approved")
    }

    /// Input: a script that is not executable and over the cap, then the same script executable (control).
    /// Expected: not executable, then too large. Why: a file that cannot run is reported as such before its
    /// size is looked at.
    @Test("not executable is reported before too large")
    func notExecutableBeatsTooLarge() {
        let store = InMemoryScriptApprovalStore()
        let over = ScriptRule.maximumCheckedSize + 1
        let plain = ScriptFixtures.facts(isExecutable: false, size: over)
        #expect(ScriptFixtures.state(plain, approvals: store) == .notExecutable)
        let control = ScriptFixtures.state(ScriptFixtures.facts(size: over), approvals: store)
        #expect(control == .tooLarge, "the control must be too large")
    }

    /// Input: an approval of the cap size, then the file one byte over the cap (it no longer matches), then
    /// the file at the cap (control). Expected: too large, then runnable. Why: a file over the cap is refused
    /// before its approval is compared, so it is never reported as changed and never hashed.
    @Test("too large is reported before changed")
    func tooLargeBeatsChanged() {
        let approvals = InMemoryScriptApprovalStore()
        let cap = ScriptRule.maximumCheckedSize
        approvals.setApproval(ScriptFixtures.approval(size: cap), forPath: ScriptFixtures.scriptPath)
        let over = ScriptFixtures.facts(size: cap + 1)
        #expect(ScriptFixtures.state(over, approvals: approvals) == .tooLarge)
        let atCap = ScriptFixtures.facts(size: cap)
        #expect(
            ScriptFixtures.state(atCap, approvals: approvals) == .runnable, "the control must be runnable")
    }
}
