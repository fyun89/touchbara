import Testing

@testable import TouchbaraCore

/// The lines of the builder's Type pop-up: each line is a kind or a separator, and the kinds form three groups. The
/// order of the lines is the order a user reads, so the groups and the separators are pinned here.
@Suite("Type pop-up menu")
struct ButtonTypeMenuTests {
    /// Input: the kinds of the menu, read in line order without the separators. Expected: Open App, Open Website,
    /// Send Shortcut, Type Text, Run Steps and Run Script, in that order. Why: this is the order the pop-up shows.
    @Test("the menu lists the six kinds in its order")
    func menuListsTheSixKindsInItsOrder() {
        #expect(
            ButtonTypeMenu.types == [.openApp, .openWebsite, .sendShortcut, .typeText, .runSteps, .runScript])
    }

    /// Input: the full list of lines. Expected: the kinds of the first group, a separator, the kinds of the second
    /// group, a separator, and the one kind of the last group. Why: the separators divide the kinds into the groups
    /// that keep the key-sending kinds together and the script kind apart.
    @Test("two separators divide the kinds into three groups")
    func twoSeparatorsDivideThreeGroups() {
        #expect(
            ButtonTypeMenu.entries == [
                .kind(.openApp), .kind(.openWebsite), .separator,
                .kind(.sendShortcut), .kind(.typeText), .kind(.runSteps), .separator,
                .kind(.runScript)
            ])
    }

    /// Input: the kinds on the menu, and every kind the enum has. Expected: the same kinds, each listed once. Why: a
    /// kind missing from the menu could never be picked, and a kind listed twice would show twice.
    @Test("every kind is on the menu exactly once")
    func everyKindIsOnTheMenuOnce() {
        #expect(ButtonTypeMenu.types.count == ButtonType.allCases.count)
        #expect(Set(ButtonTypeMenu.types) == Set(ButtonType.allCases))
    }

    /// Input: the last kind added in the run is Type Text, then Run Steps. Expected: the next sheet starts on that
    /// kind. Why: a sheet opened after a macro button was added starts on the same kind, as it does for the others.
    @Test("a sheet after a Type Text or Run Steps button starts on that kind")
    func startingTypeAcceptsTheMacroKinds() {
        #expect(ButtonSheetState.startingType(lastAdded: .typeText) == .typeText)
        #expect(ButtonSheetState.startingType(lastAdded: .runSteps) == .runSteps)
    }

    /// Input: a new sheet on Type Text and a new sheet on Run Steps, with nothing else given. Expected: neither shows a
    /// target row. Why: a macro kind's words are its text and its steps, not a target, so the sheet has no target row.
    @Test("a new Type Text or Run Steps sheet shows no target row")
    func macroSheetsShowNoTargetRow() {
        for type in [ButtonType.typeText, .runSteps] {
            let state = ButtonSheetState.answer(
                draft: ButtonDraft(type: type), mode: .new, appIsMissing: false, isReadOnly: false)
            #expect(state.target == nil, "\(type) shows no target row")
        }
    }
}
