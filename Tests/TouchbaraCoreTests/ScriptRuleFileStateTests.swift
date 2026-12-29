import Testing

@testable import TouchbaraCore

/// The state of a script file alone, with the switch ignored. The button sheet reads this, so a
/// file that cannot run keeps its own note and its disabled OK while script buttons are off. The bar and a press read
/// `state`, which answers `off` first while the switch is off (see ScriptRuleStateTests).
@Suite("The state of a script file, with the switch ignored")
struct ScriptRuleFileStateTests {
    /// One file the sheet can meet: its path, its facts, its approval if it has one, and the state it is in.
    private struct FileCase: Sendable {
        let name: String
        let path: String
        let facts: ScriptFileFacts
        let approval: ScriptApproval?
        let expected: ScriptState
    }

    /// The files the sheet can meet: the five the file itself refuses, and the three that Add or OK can act on.
    private static let cases: [FileCase] = [
        FileCase(
            name: "a relative path", path: "deploy.sh", facts: ScriptFixtures.facts(), approval: nil,
            expected: .invalidPath),
        FileCase(
            name: "an AppleScript name", path: "/scripts/deploy.scpt", facts: ScriptFixtures.facts(),
            approval: nil, expected: .appleScript),
        FileCase(
            name: "a missing file", path: ScriptFixtures.scriptPath,
            facts: ScriptFixtures.facts(exists: false),
            approval: nil, expected: .missing),
        FileCase(
            name: "a file without its executable bit", path: ScriptFixtures.scriptPath,
            facts: ScriptFixtures.facts(isExecutable: false), approval: nil, expected: .notExecutable),
        FileCase(
            name: "a file over the cap", path: ScriptFixtures.scriptPath,
            facts: ScriptFixtures.facts(size: ScriptRule.maximumCheckedSize + 1), approval: nil,
            expected: .tooLarge),
        FileCase(
            name: "a file with no approval", path: ScriptFixtures.scriptPath, facts: ScriptFixtures.facts(),
            approval: nil, expected: .notApproved),
        FileCase(
            name: "a file changed since its approval", path: ScriptFixtures.scriptPath,
            facts: ScriptFixtures.facts(size: 2_048), approval: ScriptFixtures.approval(), expected: .changed),
        FileCase(
            name: "an approved file", path: ScriptFixtures.scriptPath, facts: ScriptFixtures.facts(),
            approval: ScriptFixtures.approval(), expected: .runnable)
    ]

    /// Input: each file in `cases`, with the switch ignored. Expected: the state that the case names, and never `off`.
    /// Why: the sheet shows the note of a file that cannot run and disables OK even while script buttons are
    /// off, so the answer for the file must not depend on the switch.
    @Test("the file's own state is the answer, and it is never off")
    func fileStateIsTheFilesOwnState() {
        for item in Self.cases {
            let store = InMemoryScriptApprovalStore()
            store.setApproval(item.approval, forPath: item.path)
            let state = ScriptRule.fileState(path: item.path, facts: item.facts, approvals: store)
            #expect(state == item.expected, "\(item.name): the sheet must show \(item.expected)")
        }
    }

    /// Input: each file in `cases`, once with the switch on and once with it off. Expected: with the switch on, `state`
    /// gives the same answer as `fileState`; with it off, `state` gives `off`. Why: the switch is the only thing that
    /// `state` adds, so the bar and a press stay off while the switch is off, and the sheet still reads the file.
    @Test("the switch only decides between the file's own state and off")
    func theSwitchOnlyDecidesBetweenTheFileAndOff() {
        for item in Self.cases {
            let store = InMemoryScriptApprovalStore()
            store.setApproval(item.approval, forPath: item.path)
            let file = ScriptRule.fileState(path: item.path, facts: item.facts, approvals: store)
            let switchOn = ScriptRule.state(
                path: item.path, facts: item.facts, approvals: store, enabled: true)
            let switchOff = ScriptRule.state(
                path: item.path, facts: item.facts, approvals: store, enabled: false)
            #expect(switchOn == file, "\(item.name) with the switch on")
            #expect(switchOff == .off, "\(item.name) with the switch off")
        }
    }
}
