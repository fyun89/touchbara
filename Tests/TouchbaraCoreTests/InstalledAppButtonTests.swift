import Foundation
import Testing

@testable import TouchbaraCore

/// The button an installed app becomes when the user adds it from the Hidden list. Each test gives an app and
/// the ids taken, and reads the button back.
@Suite("Button made from an installed app")
struct InstalledAppButtonTests {
    /// Four grid units, 82 points: the width every test button is given.
    private static let width = ItemWidth.fixed(WidthUnits.width(units: 4))

    /// Input: "Google Chrome" at "/Applications/Google Chrome.app", no id taken, and the test width.
    /// Expected: id "button-google-chrome", title "Google Chrome", the app's file URL as the action, the
    /// app's own icon and no symbol, and the width given. Why: an installed app becomes an ordinary Open App
    /// button, and it takes the app's icon in place of the symbol it had before.
    @Test("an installed app becomes an Open App button with its own icon and the width given")
    func appBecomesAnOpenAppButton() {
        let app = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.id == "button-google-chrome")
        #expect(item.title == "Google Chrome")
        #expect(item.kind == .button(.openURL(URL(fileURLWithPath: "/Applications/Google Chrome.app"))))
        #expect(item.symbol == nil)
        #expect(item.image == .appIcon)
        #expect(item.symbolColor == nil)
        #expect(item.explicitWidth == Self.width)
    }

    /// Input: a name of 30 characters, "Abcdefghijklmnopqrstuvwxyz1234". Expected: the title is its first 24
    /// characters, and the id is made from that title. Why: a bar title holds at most 24 characters, so a
    /// long name is cut, and the id follows the title the user sees.
    @Test("a title is cut at twenty-four characters, and the id follows the cut title")
    func longNamesAreCutAtTwentyFourCharacters() {
        let app = HiddenFixtures.app(
            "Abcdefghijklmnopqrstuvwxyz1234", at: "/Applications/Long.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.title == "Abcdefghijklmnopqrstuvwx")
        #expect(item.id == "button-abcdefghijklmnopqrstuvwx")
    }

    /// Input: 23 letters, a space and five more letters. Expected: the title is the 23 letters, because the cut ends on
    /// a space and a title keeps no space at its edge. Why: the title is trimmed after the cut, so it never ends with
    /// a space the user cannot see.
    @Test("a cut that ends on a space leaves no space at the end of the title")
    func aCutEndingOnASpaceIsTrimmed() {
        let name = String(repeating: "a", count: 23) + " bcdef"
        let app = HiddenFixtures.app(name, at: "/Applications/Spaced.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.title == String(repeating: "a", count: 23))
    }

    /// Input: a name of symbols only, "⌘⌥⇧". Expected: the title is the name, and the id is the bare fallback
    /// "button". Why: a name with no word still needs a title, and its id falls back the way a group's id does.
    @Test("a name with no word of its own keeps its title and takes the bare id")
    func symbolOnlyNamesTakeTheBareID() {
        let app = HiddenFixtures.app("⌘⌥⇧", at: "/Applications/Keys.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.title == "⌘⌥⇧")
        #expect(item.id == "button")
    }

    /// Input: "Notes" with "button-notes" already taken. Expected: id "button-notes-2". Why: an id already in use is
    /// never given again, so the new button cannot replace another one.
    @Test("an id already in use is numbered, as a group's is")
    func takenIDIsNumbered() {
        let app = HiddenFixtures.app("Notes", at: "/Applications/Notes.app", bundle: "com.apple.Notes")
        let item = InstalledAppButton.item(for: app, takenIDs: ["button-notes"], width: Self.width)
        #expect(item.id == "button-notes-2")
    }

    /// Input: an app named "Installed" with no bundle id. Expected: an id that does not start with "installed:".
    /// Why: the row id of an installed app never reaches config.json, so the button takes a button id instead.
    @Test("the button's id is never an installed row id")
    func buttonIDIsNeverAnInstalledRowID() {
        let app = HiddenFixtures.app("Installed", at: "/Applications/Installed.app", bundle: nil)
        let item = InstalledAppButton.item(for: app, takenIDs: [], width: Self.width)
        #expect(item.id == "button-installed")
        #expect(item.id.hasPrefix(InstalledAppEntry.rowIDPrefix) == false)
    }
}
