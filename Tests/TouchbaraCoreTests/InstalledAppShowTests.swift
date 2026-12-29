import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Showing an installed app on the shown group. The app becomes an Open App button with the app's icon, its
/// id is free across every group and Hidden, and a bar with no room refuses it and keeps the draft as it was.
@Suite("Showing an installed app on the bar")
struct InstalledAppShowTests {
    /// The width measure the builder uses in tests: seven points a character, 18 for an icon and a gap of 4.
    private let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)
    /// Google Chrome, installed in the Applications folder with its bundle id.
    private let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")

    /// Input: the default function-key group at 1200 points, and Chrome shown after its first item. Expected:
    /// the new button comes right after that item, with the id "button-google-chrome", the title, the app
    /// file as its action, the app's icon, no symbol, and the width the builder's fit rule gives it. Why: a
    /// shown app is an Open App button the user can edit, and it takes the place Show gives.
    @Test("showing an app places its Open App button after the selected item, with the app's icon")
    func showsAfterTheSelectedItem() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let first = try #require(session.items.first).id
        #expect(session.showInstalledApp(chrome, after: first, width: measure) == .applied)
        let placed = try #require(session.items.dropFirst().first)
        #expect(placed.id == "button-google-chrome")
        #expect(placed.title == "Google Chrome")
        #expect(placed.kind == .button(.openURL(URL(fileURLWithPath: chrome.path))))
        #expect(placed.image == .appIcon)
        #expect(placed.symbol == nil)
        #expect(placed.explicitWidth == measure.width(for: placed))
    }

    /// Input: an unused user button already holds the id "button-google-chrome". Expected: the app's button
    /// takes "button-google-chrome-2", and no id is held twice across the groups and unused. Why: every item
    /// id of every group and of unused is taken, so an installed app never shares an id with another button.
    @Test("the new button's id is free across every group and the unused items")
    func idIsFreeAcrossTheConfig() throws {
        var config = ConfigDocument.defaults
        config.unused.append(
            BarItem(
                id: "button-google-chrome", kind: .button(.openURL(URL(string: "https://example.com")!)),
                title: "Site", width: .fixed(100)))
        var session = try EditFixtures.session(config, width: 1200)
        #expect(session.showInstalledApp(chrome, after: nil, width: measure) == .applied)
        #expect(session.items.last?.id == "button-google-chrome-2")
        let everyID = session.resultingConfig.allItems.map(\.id)
        #expect(Set(everyID).count == everyID.count)
    }

    /// Input: the default function-key group at 1034 points, where the default row exactly fills the bar, so
    /// one more button drops one. Expected: the app is refused as too big for the bar, and the draft is
    /// unchanged. Why: a full bar refuses an installed app and leaves it in Hidden, with the bar-full note,
    /// unlike a built button that waits in Unused.
    @Test("a bar with no room refuses the app, and the draft stays as it was")
    func fullBarRefusesTheApp() throws {
        let before = try EditFixtures.session(ConfigDocument.defaults, width: 1034)
        var session = before
        #expect(session.showInstalledApp(chrome, after: nil, width: measure) == .refused(.barFull))
        #expect(session == before)
    }

    /// Input: Chrome shown with no selected item. Expected: the app's button is the last item of the group.
    /// Why: with no Displayed row selected the place is the end of the items, as Show places an entry.
    @Test("with no selected item the app goes to the end of the items")
    func noSelectionPutsTheAppLast() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        #expect(session.showInstalledApp(chrome, after: nil, width: measure) == .applied)
        #expect(session.items.last?.id == "button-google-chrome")
    }
}
