import Testing

@testable import TouchbaraCore

@Suite("Full screen visibility")
struct FullScreenVisibilityTests {
    @Test("the bar is not shown before the first check, so it cannot flash over a full screen app at launch")
    func startsCovered() {
        // Input: a new state, before any check. Expected: covered, so the panel is not shown yet.
        let state = FullScreenVisibility()
        #expect(state.isCovered)
    }

    @Test("the first check that finds no full screen window asks for the bar to show")
    func firstCheckWithoutFullScreenShows() {
        // Input: a new state, then a check that finds no covering window. Expected: show, and not covered any more.
        var state = FullScreenVisibility()
        let change = state.update(covered: false)
        #expect(change == .show)
        #expect(!state.isCovered)
    }

    @Test("a first check that finds a full screen window asks for nothing, so the bar stays hidden")
    func firstCheckWithFullScreenAsksForNothing() {
        // Input: a new state, then a check that finds a covering window. Expected: no change, and still covered.
        var state = FullScreenVisibility()
        let change = state.update(covered: true)
        #expect(change == nil)
        #expect(state.isCovered)
    }

    @Test("a full screen window that appears asks for the bar to hide, once")
    func appearingWindowHidesOnce() {
        // Input: a shown state, then two checks that find a covering window. Expected: hide on the first check and
        // nothing on the second.
        var state = FullScreenVisibility()
        _ = state.update(covered: false)
        let first = state.update(covered: true)
        let second = state.update(covered: true)
        #expect(first == .hide)
        #expect(second == nil)
    }

    @Test("a full screen window that leaves asks for the bar to show, once")
    func leavingWindowShowsOnce() {
        // Input: a covered state, then two checks that find no covering window. Expected: show on the first check and
        // nothing on the second.
        var state = FullScreenVisibility()
        _ = state.update(covered: true)
        let first = state.update(covered: false)
        let second = state.update(covered: false)
        #expect(first == .show)
        #expect(second == nil)
    }
}
