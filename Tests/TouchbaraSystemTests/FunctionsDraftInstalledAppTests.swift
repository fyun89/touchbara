import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Showing an installed app through the Functions tab draft. The draft takes the app as an edit like any
/// Show, so Save writes it, and a bar with no room refuses it with the bar-full note.
@Suite("Functions tab draft: showing an installed app")
struct FunctionsDraftInstalledAppTests {
    /// Google Chrome, installed on the Mac with its bundle id.
    private let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")

    /// Input: the default config in a temporary folder, widened to 1400 points, and Chrome shown after the first item.
    /// Expected: the id "button-google-chrome", the draft is dirty, and the new button follows the first item with that
    /// id. Why: showing an app is an edit of the draft like any Show, so Save writes it. The draft reserves
    /// the pinned key's width, so the default row and one more button need more room than the 1200 points the
    /// other tests load at.
    @Test("showing an installed app makes the draft dirty and places its button after the selected item")
    func showingMakesTheDraftDirty() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            let first = try #require(tab.draft.session?.items.first).id
            #expect(
                tab.draft.showInstalledApp(chrome, after: first, width: PictureTabs.measure)
                    == "button-google-chrome")
            #expect(tab.draft.isDirty)
            #expect(tab.draft.session?.items.dropFirst().first?.id == "button-google-chrome")
        }
    }

    /// Input: Chrome shown, then hidden, so that its button waits in Unused under the id "button-google-chrome", and
    /// shown again. Expected: the second show answers "button-google-chrome-2", the id the button is placed under, and
    /// the shown group holds a button with that id. Why: the tab selects the row of the button the app was placed as,
    /// so the answer is the id the draft gave the button and not the id the title alone would make.
    @Test("showing again answers the id the button was placed under, when the title's id is taken")
    func showingAgainAnswersThePlacedID() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            let first = try #require(tab.draft.session?.items.first).id
            _ = tab.draft.showInstalledApp(chrome, after: first, width: PictureTabs.measure)
            #expect(tab.draft.hide("button-google-chrome"))
            let placed = tab.draft.showInstalledApp(chrome, after: first, width: PictureTabs.measure)
            #expect(placed == "button-google-chrome-2")
            #expect(tab.draft.session?.items.contains { $0.id == placed } == true)
        }
    }

    /// Input: the default config in a temporary folder, drawn at a bar where the default row exactly fills the bar,
    /// so one more button does not fit. Expected: nil, the draft stays clean, and the message is the bar-full note.
    /// Why: a full bar refuses an installed app and leaves it in Hidden with the note the bar already shows.
    @Test("a full bar refuses the app with the bar-full note and changes nothing")
    func fullBarRefusesTheApp() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1034)
            #expect(tab.draft.showInstalledApp(chrome, after: nil, width: PictureTabs.measure) == nil)
            #expect(tab.draft.isDirty == false)
            #expect(tab.draft.message == EditRefusalNote.fullBar)
        }
    }
}
