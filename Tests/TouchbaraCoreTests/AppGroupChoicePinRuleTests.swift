import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// The bar pin of the app in front, greyed for a view that app may not pin: the words of the greyed state, the press
/// that does nothing while greyed, and the look of the pin. A copy of Chrome is pinned only for Chrome.
@Suite("The bar pin of a copy another app may not pin")
struct AppGroupChoicePinRuleTests {
    /// The id of Chrome's copy, which these tests put on the bar as the view on screen.
    private let copyID = GroupID("chrome-copy")!

    /// The groups of a file that starts with Chrome's copy, which holds one of Chrome's own buttons.
    private func groups() throws -> [BarGroup] {
        Fixtures.copyFirst(Fixtures.chromeCopy([try Fixtures.chromeButton()]))
    }

    /// Input: Chrome's copy is on screen and Safari is in front. Expected: the pin is greyed with the words that name
    /// Chrome. Why: a copy of Chrome may be pinned only for Chrome.
    @Test("the bar pin is greyed for a copy of another app, and the words name the copy's app")
    func thePinIsGreyedForAnotherAppsCopy() throws {
        let words = PinRule.restriction(shown: copyID, in: try groups(), bundleID: Fixtures.safariID)
        #expect(words == "Used only with Chrome")
    }

    /// Input: the view on screen is Chrome's copy with Chrome in front, an ordinary group with Safari in front, the app
    /// view, a missing group, or no app in front. Expected: no greying. Why: a pin is greyed only for a copy of another
    /// app, and each of the other cases is a pin that may be made.
    @Test(
        "the bar pin is not greyed for the copy's own app, an ordinary group, the app view, a missing group or no app"
    )
    func thePinIsNotGreyedWhereItMayPin() throws {
        let groups = try groups()
        let chromeWords = PinRule.restriction(shown: copyID, in: groups, bundleID: Fixtures.chromeID)
        #expect(chromeWords == nil, "Chrome pins its own copy")
        let plainWords = PinRule.restriction(
            shown: Fixtures.mediaKeys, in: groups, bundleID: Fixtures.safariID)
        #expect(plainWords == nil, "an ordinary group is pinned for any app")
        let appViewWords = PinRule.restriction(
            shown: GroupID.appView, in: groups, bundleID: Fixtures.safariID)
        #expect(appViewWords == nil, "the app view is pinned for its own app")
        let noAppWords = PinRule.restriction(shown: copyID, in: groups, bundleID: nil)
        #expect(noAppWords == nil, "with no app in front nothing is greyed")
        let missing = GroupID("no-such")!
        let missingWords = PinRule.restriction(shown: missing, in: groups, bundleID: Fixtures.safariID)
        #expect(missingWords == nil, "a missing group is left to the writer's refusal")
    }

    /// Input: Chrome's copy holding only buttons that press from anywhere, with Safari in front. Expected: the pin is
    /// still greyed. Why: a pin depends only on the app the group carries, not on its buttons.
    @Test("a copy holding only buttons that press from anywhere is still pinned only for its own app")
    func aBareCopyIsStillPinnedOnlyForItsApp() {
        let bare = Fixtures.chromeCopy([Fixtures.appCommand])
        let words = PinRule.restriction(shown: bare.id, in: [bare], bundleID: Fixtures.safariID)
        #expect(words == "Used only with Chrome")
    }

    /// Input: Chrome's copy on screen with Safari in front, where media keys is the main view. Expected: the press
    /// does nothing. Why: a greyed pin is disabled, so a press of it saves nothing.
    @Test("a greyed pin does nothing when it is pressed")
    func aGreyedPinDoesNothing() throws {
        let press = PinRule.allowedPress(
            shown: copyID, main: Fixtures.mediaKeys, bundleID: Fixtures.safariID, groups: try groups())
        #expect(press == .nothing)
    }

    /// Input: Chrome's copy pressed with Chrome in front, and an ordinary group pressed with Safari in front. Expected:
    /// each press pins its view for the app in front, as before. Why: only a pin the rule refuses changes.
    @Test("a pin of a copy for its own app, and of an ordinary group for any app, pins as before")
    func aPinThatMayBeMadePinsAsBefore() throws {
        let groups = try groups()
        let copyPin = PinRule.allowedPress(
            shown: copyID, main: Fixtures.mediaKeys, bundleID: Fixtures.chromeID, groups: groups)
        #expect(copyPin == .pin(copyID, bundleID: Fixtures.chromeID))
        let plainPin = PinRule.allowedPress(
            shown: Fixtures.mediaKeys, main: Fixtures.functionKeys, bundleID: Fixtures.safariID,
            groups: groups)
        #expect(plainPin == .pin(Fixtures.mediaKeys, bundleID: Fixtures.safariID))
    }

    /// Input: the view on screen is already the main view. Expected: the press does nothing. Why: a filled pin does
    /// nothing, as the rule did before any greying.
    @Test("the filled pin still does nothing")
    func theFilledPinStillDoesNothing() throws {
        let press = PinRule.allowedPress(
            shown: Fixtures.mediaKeys, main: Fixtures.mediaKeys, bundleID: Fixtures.safariID,
            groups: try groups())
        #expect(press == .nothing)
    }

    /// Input: a greyed pin with words "Used only with Chrome". Expected: the pin is greyed, disabled, and its tooltip
    /// gives the words. Why: the look carries the state and the reason the app draws.
    @Test("a greyed pin is disabled, reports the greyed state and gives the reason as its tooltip")
    func aGreyedPinIsDisabledWithItsReason() {
        let look = PinLook(
            viewName: "Chrome", isOn: false, appName: "Safari", restriction: "Used only with Chrome")
        #expect(look.isGreyed, "the pin is greyed")
        #expect(!look.isEnabled, "a greyed pin is disabled")
        #expect(look.tooltip == "Used only with Chrome", "the tooltip gives the reason")
    }

    /// Input: a pin with no restriction, for Safari. Expected: the pin is enabled, not greyed, and its tooltip is the
    /// pin's own words. Why: the look is unchanged for every pin the rule allows.
    @Test("a pin with no restriction looks as it did before")
    func aPinWithNoRestrictionLooksAsBefore() {
        let look = PinLook(viewName: "Media Keys", isOn: false, appName: "Safari")
        #expect(!look.isGreyed)
        #expect(look.isEnabled)
        #expect(look.tooltip == "Pin Media Keys for Safari")
    }

    /// Input: a restriction, but no app in front. Expected: the pin is not greyed and says where the Default Group is
    /// set. Why: with no app there is no pin to grey, and the no-app words win.
    @Test("with no app in front the pin is disabled with the Default Group words, not greyed")
    func noAppWinsOverARestriction() {
        let look = PinLook(
            viewName: "Chrome", isOn: false, appName: nil, restriction: "Used only with Chrome")
        #expect(!look.isGreyed)
        #expect(!look.isEnabled)
        #expect(look.tooltip == "Set the Default Group in Settings > General.")
    }
}
