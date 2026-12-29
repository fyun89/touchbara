import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore

/// The id an installed app's button is placed under, which the draft answers to the tab so that the tab
/// selects the row the app was placed as. The answer is the id the show gives the button, whether or not the
/// id its title makes is taken.
@Suite("Placed id of an installed app's button")
struct InstalledAppButtonPlacementTests {
    /// The width measure the builder uses in tests: seven points a character, 18 for an icon and a gap of 4.
    private let measure = ButtonWidth(titleWidth: { CGFloat($0.count) * 7 }, iconWidth: 18, gap: 4)
    /// Google Chrome, installed in the Applications folder with its bundle id.
    private let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")

    /// Input: the default function-key group at 1200 points, and Chrome shown after its first item. Expected:
    /// the id the placement reports is "button-google-chrome", and it is the id of the button the show
    /// places. Why: the draft answers this id to the tab, which selects the row of that button.
    @Test("the reported id is the id of the button the show places")
    func reportedIDIsThePlacedID() throws {
        var session = try EditFixtures.session(ConfigDocument.defaults, width: 1200)
        let first = try #require(session.items.first).id
        let reported = session.installedAppButtonID(for: chrome, width: measure)
        #expect(session.showInstalledApp(chrome, after: first, width: measure) == .applied)
        #expect(session.items.dropFirst().first?.id == reported)
        #expect(reported == "button-google-chrome")
    }

    /// Input: an unused item already holds the id "button-google-chrome", and Chrome is shown at the end of
    /// the group. Expected: the reported id is "button-google-chrome-2", which is the id the show places the
    /// button under. Why: the reported id must be free across every group and unused, the
    /// same as the show's id is.
    @Test("the reported id skips an id that an unused item holds, as the show does")
    func reportedIDSkipsTakenIDs() throws {
        var config = ConfigDocument.defaults
        config.unused.append(
            BarItem(
                id: "button-google-chrome", kind: .button(.openURL(URL(string: "https://example.com")!)),
                title: "Site", width: .fixed(100)))
        var session = try EditFixtures.session(config, width: 1200)
        let reported = session.installedAppButtonID(for: chrome, width: measure)
        #expect(session.showInstalledApp(chrome, after: nil, width: measure) == .applied)
        #expect(session.items.last?.id == reported)
        #expect(reported == "button-google-chrome-2")
    }
}
