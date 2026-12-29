import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// Showing an installed app at a place on the shown group, as a drop on Displayed does. A drop at place n
/// makes the same button Show makes after the item before n, and a bar with no room refuses it as Show does.
@Suite("Dropping an installed app at a place on the bar")
struct InstalledAppShowAtPlaceTests {
    /// The width measure the builder uses in tests: seven points a character, 18 for an icon and a gap of 4.
    private let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)
    /// Google Chrome, installed in the Applications folder with its bundle id.
    private let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")

    /// Input: the default function-key group at 1200 points, and Chrome dropped at place 2, which is the
    /// place after the second item. Expected: the same session Show gives when Chrome is shown after that
    /// second item. Why: the drop and Show share one way of making the button, so the two cannot drift apart.
    @Test("a drop at a place makes the same button Show makes after the item before that place")
    func dropMatchesShowAfterTheItemBefore() throws {
        var dropped = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        var shown = dropped
        let before = try #require(dropped.items.dropFirst().first).id
        #expect(dropped.showInstalledApp(chrome, at: 2, width: measure) == .applied)
        #expect(shown.showInstalledApp(chrome, after: before, width: measure) == .applied)
        #expect(dropped == shown)
        #expect(dropped.items[2].id == "button-google-chrome")
    }

    /// Input: the default function-key group at 1200 points, and Chrome dropped at the place after the last
    /// item. Expected: applied, and the new button is the last item. Why: a drop below the last item lands at
    /// the end of the items, as Show places an app with no selected item.
    @Test("a drop at the end of the items makes the button the last item")
    func dropAtTheEndMakesTheButtonLast() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let end = session.items.count
        #expect(session.showInstalledApp(chrome, at: end, width: measure) == .applied)
        #expect(session.items.last?.id == "button-google-chrome")
    }

    /// Input: the default function-key group at 1034 points, where the default row exactly fills the bar, so
    /// one more button does not fit, and Chrome dropped at place 0. Expected: refused as too big for the bar,
    /// and the session unchanged. Why: a drop on a full bar is refused as Show is,
    /// so the app stays in Hidden.
    @Test("a drop on a full bar is refused and changes nothing")
    func fullBarRefusesTheDrop() throws {
        let before = try EditFixtures.session(ConfigDocument.defaults, width: 1034)
        var session = before
        #expect(session.showInstalledApp(chrome, at: 0, width: measure) == .refused(.barFull))
        #expect(session == before)
    }

    /// Input: the default function-key group at 1200 points, and Chrome dropped at a place one past the last item.
    /// Expected: refused as an invalid index, and the session unchanged. Why: a place past the items is no place
    /// on the group, so the draft refuses it rather than putting the app somewhere else.
    @Test("a place past the last item is refused and changes nothing")
    func placePastTheItemsIsRefused() throws {
        let before = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        var session = before
        #expect(
            session.showInstalledApp(chrome, at: before.items.count + 1, width: measure)
                == .refused(.invalidIndex))
        #expect(session == before)
    }
}
