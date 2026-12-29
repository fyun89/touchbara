import Testing

@testable import TouchbaraCore

/// Whether the bar draws the app view, and with which content: the app view is drawn only while it is the view on
/// screen, the bar is not edited and an app with a preset is in front.
@Suite("Whether the bar draws the app view")
struct AppViewDrawnTests {
    // Input: the app view on screen, the bar not edited, Chrome's preset in front, at 400 points on page 1.
    // Expected: the content of that page, as `AppViewContent` gives it. Why: this is the one case in which the bar
    // draws the app view, and the page on screen is the page drawn.
    @Test("the app view on screen, with its preset and not editing, is drawn on its page")
    func theAppViewOnScreenWithItsPresetAndNotEditingIsDrawnOnItsPage() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let drawn = AppViewContent.drawn(
            isEditing: false, isAppViewShown: true, preset: chrome, width: 400, page: 1)
        #expect(drawn == AppViewContent(preset: chrome, width: 400, page: 1))
    }

    // Input: the app view on screen and Chrome's preset in front, but the bar is being edited. Expected: nothing
    // is drawn. Why: an edit shows the draft of the group the popup edits, so no app view takes the bar while it
    // is edited.
    @Test("nothing is drawn while the bar is edited")
    func nothingIsDrawnWhileTheBarIsEdited() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let drawn = AppViewContent.drawn(
            isEditing: true, isAppViewShown: true, preset: chrome, width: 400, page: 0)
        #expect(drawn == nil)
    }

    // Input: a group on screen, not the app view, with Chrome's preset in front and the bar not edited.
    // Expected: nothing is drawn. Why: the app view is drawn only while it is the view on screen, so a group on
    // screen keeps its own items.
    @Test("nothing is drawn while another view is on screen")
    func nothingIsDrawnWhileAnotherViewIsOnScreen() throws {
        let chrome = try BarViewsFixtures.preset(BarViewsFixtures.chromeID)
        let drawn = AppViewContent.drawn(
            isEditing: false, isAppViewShown: false, preset: chrome, width: 400, page: 0)
        #expect(drawn == nil)
    }

    // Input: the app view on screen and the bar not edited, but no app with a preset in front. Expected: nothing is
    // drawn. Why: without a preset there is no content to draw, and the bar keeps the view it has.
    @Test("nothing is drawn with no app with a preset in front")
    func nothingIsDrawnWithNoAppWithAPresetInFront() {
        let drawn = AppViewContent.drawn(
            isEditing: false, isAppViewShown: true, preset: nil, width: 400, page: 0)
        #expect(drawn == nil)
    }
}
