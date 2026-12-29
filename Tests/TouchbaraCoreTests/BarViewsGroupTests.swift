import Testing

@testable import TouchbaraCore

/// The group a view of a bar's view list stands for: a group id stands for itself, and the app view stands for the
/// group the Edit Bar works on, which is never the app view.
@Suite("The group a view of the view list stands for")
struct BarViewsGroupTests {
    // Input: Chrome in front with take-over on, so the main view is the app view, and the two prebuilt groups.
    // Expected: the app view stands for function keys, the global main group, and never for itself. Why: the Edit
    // Bar works on a real group, so the app view must map to one.
    @Test("the app view stands for the global main group, never the app view itself")
    func theAppViewStandsForTheGlobalMainGroup() {
        let views = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.chromeID)
        #expect(views.main == GroupID.appView)
        #expect(views.group(for: GroupID.appView) == BarViewsFixtures.functionKeys)
    }

    // Input: Chrome in front, whose own pin names media keys, so the bar's main view is media keys. The global
    // main group is function keys. Expected: the app view still stands for function keys. Why: the Edit Bar
    // follows the global main group, and an app's pin never changes which group it edits.
    @Test("the app view stands for the global main group, whatever the app's own pin names")
    func theAppViewStandsForTheGlobalMainGroupWhateverTheAppsOwnPinNames() {
        let document = BarViewsFixtures.document(
            appMainViews: [BarViewsFixtures.chromeID: BarViewsFixtures.mediaKeys.rawValue])
        let views = BarViews(document: document, frontBundleID: BarViewsFixtures.chromeID)
        #expect(views.main == BarViewsFixtures.mediaKeys)
        #expect(views.group(for: GroupID.appView) == BarViewsFixtures.functionKeys)
    }

    // Input: a group id of the list, with Chrome in front and with no app in front. Expected: each group id stands
    // for itself. Why: only the app view is not a group of the file, so no other id is mapped.
    @Test("a group id stands for itself, with or without an app in front")
    func aGroupIDStandsForItselfWithOrWithoutAnAppInFront() {
        let withApp = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: BarViewsFixtures.chromeID)
        let withoutApp = BarViews(document: BarViewsFixtures.twoGroups, frontBundleID: nil)
        #expect(withApp.group(for: BarViewsFixtures.mediaKeys) == BarViewsFixtures.mediaKeys)
        #expect(withoutApp.group(for: BarViewsFixtures.functionKeys) == BarViewsFixtures.functionKeys)
    }
}
