import Testing

@testable import TouchbaraCore

/// The views the page tests name: two groups, and the app view of two apps, which a focus change moves between.
private let functionKeys = ViewKey.group(BarViewsFixtures.functionKeys)
private let mediaKeys = ViewKey.group(BarViewsFixtures.mediaKeys)
private let chrome = ViewKey.app(BarViewsFixtures.chromeID)
private let safari = ViewKey.app(BarViewsFixtures.safariID)

/// The page an app view shows: the More turns it to the next page, and a change of the view on screen puts it back to
/// the first page, so a page turned on one view never carries over to another.
@Suite("The page an app view shows")
struct AppViewPageTests {
    // Input: a new page with no view named. Expected: page 0, the first page. Why: an app view opens on its first page.
    @Test("a new page starts on the first page")
    func aNewPageStartsOnTheFirstPage() {
        let page = AppViewPage()
        #expect(page.page == 0)
    }

    // Input: Chrome's app view named on screen, then the More pressed twice. Expected: page 2, counted from 0. Why:
    // each press shows the next page, and the count wraps only in `AppViewFit`, so no page is counted here.
    @Test("each press of the More shows the next page")
    func eachPressOfTheMoreShowsTheNextPage() {
        var page = AppViewPage()
        page.show(chrome)
        page.turn()
        page.turn()
        #expect(page.page == 2)
    }

    // Input: Chrome's app view turned to page 1, then the same view named again. Expected: page 1 stays. Why: a view
    // that is still on screen keeps the page the user turned to.
    @Test("naming the same view again keeps the page")
    func namingTheSameViewAgainKeepsThePage() {
        var page = AppViewPage()
        page.show(chrome)
        page.turn()
        page.show(chrome)
        #expect(page.page == 1)
    }

    // Input: Chrome's app view turned to page 1, then the function-keys group named on screen. Expected: page 0.
    // Why: a group is another view, so the page of the app view does not carry over to it.
    @Test("a group named on screen puts the page back to the first page")
    func aGroupNamedOnScreenPutsThePageBackToTheFirstPage() {
        var page = AppViewPage()
        page.show(chrome)
        page.turn()
        page.show(functionKeys)
        #expect(page.page == 0)
    }

    // Input: Chrome's app view turned to page 1, then Safari's app view named. Expected: page 0. Why: the app view of
    // another app is another view, even though the view has the same id on the bar.
    @Test("another app's app view puts the page back to the first page")
    func anotherAppsAppViewPutsThePageBackToTheFirstPage() {
        var page = AppViewPage()
        page.show(chrome)
        page.turn()
        page.show(safari)
        #expect(page.page == 0)
    }

    // Input: Chrome's app view turned to page 1, then a group, then Chrome's app view again. Expected: page 0. Why: a
    // view that was left and is shown again starts on its first page, since another view was on screen in between.
    @Test("a view left and shown again starts on the first page")
    func aViewLeftAndShownAgainStartsOnTheFirstPage() {
        var page = AppViewPage()
        page.show(chrome)
        page.turn()
        page.show(mediaKeys)
        page.show(chrome)
        #expect(page.page == 0)
    }

    // Input: the More pressed before any view is named, then the view named. Expected: page 0. Why: the first view a
    // page is named for starts on its first page, whatever was turned before it was named.
    @Test("the first view named starts on the first page, even after a turn")
    func theFirstViewNamedStartsOnTheFirstPageEvenAfterATurn() {
        var page = AppViewPage()
        page.turn()
        page.show(chrome)
        #expect(page.page == 0)
    }
}
