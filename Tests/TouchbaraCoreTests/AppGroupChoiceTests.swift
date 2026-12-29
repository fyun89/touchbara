import Testing

@testable import TouchbaraCore

private typealias Fixtures = AppGroupChoiceFixtures

/// Where a group may be chosen: the Default Group, the Secondary Group, the group holding fn shows, or the pin of
/// one app. A group no app carries is open to every use. A copy of an app that holds a button pressing for its app
/// may not be a bar-wide choice, since that button works only with its app in front. A copy may be pinned only for
/// the app it carries, whatever its buttons, and a copy with no press button restricts nothing bar-wide.
@Suite("Where a marked group may be chosen")
struct AppGroupChoiceTests {
    /// The uses of a bar-wide choice, which all read the press buttons of a group the same way.
    private let barWideUses: [GroupUse] = [.defaultGroup, .secondaryGroup, .holdingFn]

    /// Input: a group no app carries, holding a button that presses for Chrome. Expected: it may be chosen for
    /// every use, and no reason is given. Why: the rule reads only a group marked for an app, so an
    /// ordinary group is never greyed.
    @Test("a group no app carries may be chosen for every use, even one that holds a press button")
    func anOrdinaryGroupMayBeChosenForEveryUse() throws {
        let plain = Fixtures.group("plain", name: "Plain", items: [try Fixtures.chromeButton()])
        let uses = barWideUses + [.pin(bundleID: Fixtures.chromeID), .pin(bundleID: Fixtures.safariID)]
        for use in uses {
            #expect(AppGroupChoice.allows(plain, for: use), "an ordinary group may be chosen for \(use)")
            let reason = AppGroupChoice.restriction(of: plain, for: use)
            #expect(reason == nil, "an ordinary group gives no reason")
        }
    }

    /// Input: Chrome's copy holding a button that presses for Chrome. Expected: it may not be the Default Group,
    /// the Secondary Group or the group holding fn shows, and the reason names Chrome. Why: that button works only
    /// while Chrome is in front, so the copy is not a bar-wide choice.
    @Test("a copy holding a button that presses for its app is no bar-wide choice, and names the app")
    func aCopyWithAPressButtonIsNoBarWideChoice() throws {
        let copy = Fixtures.chromeCopy([try Fixtures.chromeButton()])
        for use in barWideUses {
            #expect(!AppGroupChoice.allows(copy, for: use), "the copy may not be chosen for \(use)")
            #expect(AppGroupChoice.restriction(of: copy, for: use) == "Used only with Chrome")
        }
    }

    /// Input: Chrome's copy holding only a button that presses from anywhere and a custom button. Expected:
    /// it may be chosen for every bar-wide use. Why: neither button has a press target, so the copy
    /// restricts nothing.
    @Test("a copy holding only buttons that press from anywhere restricts nothing as a bar-wide choice")
    func aCopyWithOnlyAnywhereButtonsIsAnyBarChoice() {
        let copy = Fixtures.chromeCopy([Fixtures.appCommand, Fixtures.customButton])
        for use in barWideUses {
            #expect(AppGroupChoice.allows(copy, for: use), "the copy with no press button may be \(use)")
        }
    }

    /// Input: Chrome's copy with no items at all. Expected: it may be chosen for every bar-wide use. Why: a copy
    /// with no press button has nothing that works only in Chrome.
    @Test("an empty copy restricts nothing as a bar-wide choice")
    func anEmptyCopyIsAnyBarChoice() {
        let copy = Fixtures.chromeCopy([])
        for use in barWideUses {
            #expect(AppGroupChoice.allows(copy, for: use), "an empty copy may be \(use)")
        }
    }

    /// Input: Chrome's copy with a press button, and a copy with only a button from anywhere, each checked for
    /// Safari and for Chrome. Expected: Chrome may pin either, Safari may pin neither, and the reason names Chrome.
    /// Why: a copy is pinned only for the app it carries, whatever its buttons.
    @Test("a copy may be pinned only for the app it carries, whatever its buttons")
    func aCopyIsPinnedOnlyForItsApp() throws {
        let copy = Fixtures.chromeCopy([try Fixtures.chromeButton()])
        let bare = Fixtures.chromeCopy([Fixtures.appCommand])
        let chromePin = GroupUse.pin(bundleID: Fixtures.chromeID)
        let safariPin = GroupUse.pin(bundleID: Fixtures.safariID)
        #expect(AppGroupChoice.allows(copy, for: chromePin), "Chrome may pin its copy")
        #expect(!AppGroupChoice.allows(copy, for: safariPin), "Safari may not pin Chrome's copy")
        #expect(AppGroupChoice.restriction(of: copy, for: safariPin) == "Used only with Chrome")
        #expect(!AppGroupChoice.allows(bare, for: safariPin), "a bare copy is pinned for Chrome only")
        #expect(AppGroupChoice.allows(bare, for: chromePin), "Chrome may pin a bare copy")
    }

    /// Input: a copy of Safari, and a copy of an app with no preset holding a press button, each checked for another
    /// app. Expected: the reason names Safari by its short name, and the unknown app by its bundle id. Why: a reason
    /// reads the name a preset gives, and falls back to the bundle id when no preset belongs to the app.
    @Test("the reason names the copy's app by its short name, or by its bundle id with no preset")
    func theReasonNamesTheCopysApp() throws {
        let safariCopy = Fixtures.group("safari-copy", name: "Safari", app: Fixtures.safariID)
        let chromePin = GroupUse.pin(bundleID: Fixtures.chromeID)
        #expect(AppGroupChoice.restriction(of: safariCopy, for: chromePin) == "Used only with Safari")
        let items = [try Fixtures.chromeButton()]
        let unknown = Fixtures.group("notes-copy", name: "Notes", items: items, app: "com.example.notes")
        let bundleReason = "Used only with com.example.notes"
        #expect(AppGroupChoice.restriction(of: unknown, for: .defaultGroup) == bundleReason)
        #expect(
            AppGroupChoice.restriction(of: unknown, for: .pin(bundleID: Fixtures.safariID)) == bundleReason)
    }

    /// Input: a group marked with the empty text, holding a press button. Expected: it restricts nothing for any
    /// use. Why: an empty mark is no mark, as `AppPresets` reads an empty bundle id as no app.
    @Test("an empty app mark is no mark, so the group restricts nothing")
    func anEmptyAppMarkRestrictsNothing() throws {
        let odd = Fixtures.group("odd", name: "Odd", items: [try Fixtures.chromeButton()], app: "")
        let uses = barWideUses + [GroupUse.pin(bundleID: Fixtures.chromeID)]
        for use in uses {
            #expect(AppGroupChoice.allows(odd, for: use), "an empty mark restricts nothing for \(use)")
        }
    }
}
