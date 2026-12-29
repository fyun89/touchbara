import Foundation
import Testing
import TouchbaraCore

@testable import TouchbaraSystem

/// Dropping an installed app row of Hidden on Displayed, through the Functions tab draft. The draft takes the
/// app as an edit like any Show, so Save writes it, and a full bar refuses it with the bar-full note.
@Suite("Functions tab draft: dropping an installed app at a place")
struct FunctionsDraftDropInstalledTests {
    /// Google Chrome, installed on the Mac with its bundle id.
    private let chrome = InstalledAppEntry(
        name: "Google Chrome", path: "/Applications/Google Chrome.app", bundleID: "com.google.Chrome")

    /// Input: the default config in a temporary folder, widened to 1400 points, and Chrome dropped at place 1.
    /// Expected: the id "button-google-chrome" (the id of the new button, which is the second item), and the draft is
    /// dirty. Why: a drop is an edit of the draft like any Show, so Save writes it, and the tab selects the row the
    /// drop placed.
    @Test("dropping an installed app at a place makes the draft dirty and places its button there")
    func droppingMakesTheDraftDirty() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1400)
            #expect(
                tab.draft.showInstalledApp(chrome, at: 1, width: PictureTabs.measure)
                    == "button-google-chrome")
            #expect(tab.draft.isDirty)
            #expect(tab.draft.session?.items.dropFirst().first?.id == "button-google-chrome")
        }
    }

    /// Input: the default config in a temporary folder at 1034 points, where the default row exactly fills the
    /// bar, and Chrome dropped at place 0. Expected: nil, the draft stays clean, and the message is the bar-full note.
    /// Why: a full bar refuses a dropped app with the note Show already gives.
    @Test("a drop on a full bar is refused with the bar-full note and changes nothing")
    func fullBarRefusesTheDrop() throws {
        try withTemporaryDirectory { folder in
            let tab = try PictureTabs.makeTab(in: folder)
            tab.draft.setBarWidth(1034)
            #expect(tab.draft.showInstalledApp(chrome, at: 0, width: PictureTabs.measure) == nil)
            #expect(tab.draft.isDirty == false)
            #expect(tab.draft.message == EditRefusalNote.fullBar)
        }
    }
}
