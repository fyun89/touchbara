import Testing

@testable import TouchbaraSystem

@Suite("Edit escape rule")
struct EditEscapeRuleTests {
    @Test("escape with no changes leaves at once")
    func noChanges() {
        #expect(EditEscapeRule.action(isDirty: false, isAskingToSave: false) == .leave)
    }

    @Test("escape with no changes leaves even when a question is open")
    func noChangesWhileAsking() {
        #expect(EditEscapeRule.action(isDirty: false, isAskingToSave: true) == .leave)
    }

    @Test("escape with changes asks whether to save")
    func changesAsk() {
        #expect(EditEscapeRule.action(isDirty: true, isAskingToSave: false) == .askToSave)
    }

    @Test("escape with changes and a question open closes the question")
    func changesWhileAsking() {
        #expect(EditEscapeRule.action(isDirty: true, isAskingToSave: true) == .closeQuestion)
    }
}
