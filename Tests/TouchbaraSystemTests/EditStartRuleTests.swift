import Testing

@testable import TouchbaraSystem

@Suite("When Edit Bar may start")
struct EditStartRuleTests {
    @Test("Edit Bar starts when the file is usable and nothing else blocks it")
    func startsWhenEverythingIsClear() {
        // Input: no file problem, not editing, no full screen window. Expected: it can start.
        #expect(EditStartRule.canStart(fileProblem: nil, isEditing: false, fullScreenCovered: false))
    }

    @Test("a config file problem stops Edit Bar")
    func fileProblemStopsIt() {
        // Input: the config file cannot be used. Expected: it cannot start, for the menu and for the start action alike.
        let blocked = EditStartRule.canStart(
            fileProblem: "Config file is broken.", isEditing: false, fullScreenCovered: false)
        #expect(!blocked)
    }

    @Test("a running edit stops a second start")
    func editingStopsIt() {
        // Input: edit mode is already on. Expected: it cannot start again.
        #expect(!EditStartRule.canStart(fileProblem: nil, isEditing: true, fullScreenCovered: false))
    }

    @Test("a full screen window stops Edit Bar")
    func fullScreenStopsIt() {
        // Input: a full screen window covers the display. Expected: it cannot start.
        #expect(!EditStartRule.canStart(fileProblem: nil, isEditing: false, fullScreenCovered: true))
    }
}
