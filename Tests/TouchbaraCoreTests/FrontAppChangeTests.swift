import Testing

@testable import TouchbaraCore

/// The bundle id of Touchbara itself, as its own app bundle carries it in these tests.
private let ownBundleID = "dev.touchbara.app"

/// Which reports of the app in front change the view list of the bar. Touchbara in front changes nothing: its own
/// windows take the focus and give it back, and the app behind them keeps its views.
@Suite("Which front app reports change the view list")
struct FrontAppChangeTests {
    // Input: Touchbara's own bundle id reported as the app in front. Expected: no change. Why: no view list is
    // built for Touchbara, so the app view of the app behind it stays on the bar while Settings is open.
    @Test("Touchbara in front changes no views")
    func touchbaraInFrontChangesNoViews() {
        #expect(FrontAppChange.changesViews(bundleID: ownBundleID, ownBundleID: ownBundleID) == false)
    }

    // Input: Chrome reported as the app in front, with Touchbara's own bundle id known. Expected: a change. Why:
    // any other app is a view list of its own, with or without a preset.
    @Test("another app in front changes the views")
    func anotherAppInFrontChangesTheViews() {
        #expect(FrontAppChange.changesViews(bundleID: BarViewsFixtures.chromeID, ownBundleID: ownBundleID))
    }

    // Input: no app in front, which a regular app with no bundle id reports, with Touchbara's bundle id known.
    // Expected: a change. Why: the bar must drop the app view of the app that left, so a nil report is a change.
    @Test("no app in front changes the views")
    func noAppInFrontChangesTheViews() {
        #expect(FrontAppChange.changesViews(bundleID: nil, ownBundleID: ownBundleID))
    }

    // Input: Chrome reported as the app in front, and no own bundle id known. Expected: a change. Why: without
    // Touchbara's bundle id nothing can be ruled out as Touchbara, so every report changes the views.
    @Test("with no own bundle id known, every app changes the views")
    func withNoOwnBundleIDKnownEveryAppChangesTheViews() {
        #expect(FrontAppChange.changesViews(bundleID: BarViewsFixtures.chromeID, ownBundleID: nil))
    }
}
