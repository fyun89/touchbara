import Testing

@testable import TouchbaraCore

/// Show for an installed app row of the Hidden list. An installed row is no entry of the
/// model's Hidden rows, so the tab says that one is selected with `installedSelected`, and Show follows it.
@Suite("Functions tab Show for an installed app row")
struct FunctionsActionsInstalledTests {
    /// Input: an installed app row selected in Hidden, on a draft that can be edited. Expected: Show is enabled, and
    /// the Displayed commands stay off, since no Displayed row is selected. Why: an installed row can be shown on the
    /// group, as Double-click, Return and Show do.
    @Test("an installed row selected in Hidden enables Show")
    func installedSelectionEnablesShow() throws {
        let model = FunctionsListModel(
            session: try EditFixtures.session(ConfigDocument.defaults, width: 1200))
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: false,
            installedSelected: true)
        #expect(actions.canShow)
        #expect(actions.canHide == false)
    }

    /// Input: an installed app row selected in Hidden, on a read-only draft, which an active Edit Bar or an invalid
    /// makes. Expected: Show is off. Why: a read-only draft offers no edit at all.
    @Test("a read-only draft offers no Show for an installed row")
    func readOnlyDraftOffersNoInstalledShow() throws {
        let model = FunctionsListModel(
            session: try EditFixtures.session(ConfigDocument.defaults, width: 1200))
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: true,
            installedSelected: true)
        #expect(actions.canShow == false)
    }

    /// Input: no row selected in Hidden and no installed row selected. Expected: Show is off. Why: Show needs a row
    /// to place, so the default of the new parameter changes nothing for the tab's existing selections.
    @Test("with no Hidden row selected Show stays off")
    func noHiddenSelectionKeepsShowOff() throws {
        let model = FunctionsListModel(
            session: try EditFixtures.session(ConfigDocument.defaults, width: 1200))
        let actions = FunctionsActions(
            model: model, displayedSelection: nil, hiddenSelection: nil, isDirty: false, isReadOnly: false)
        #expect(actions.canShow == false)
    }
}
