import Testing

@testable import TouchbaraCore

/// The title a bar button draws for an item, and the words the item is known by: the text a hover and VoiceOver give
/// when the bar cuts the title short or hides it. The rule lives in Core so that the app asks it, and no view copies it
/// (the tooltip of a button whose title is its id).
@Suite("The title and the words a bar item shows")
struct BarItemTextTests {
    /// Input: a button item with the id "volume.up", no title and no symbol, so the button has no icon. Expected:
    /// the title is "volume.up". Why: a button with neither an icon nor a name would be a blank control, so its id is
    /// drawn.
    @Test("an item with no symbol and no title shows its id as its title")
    func idIsTheTitleWithNoSymbolAndNoTitle() {
        let item = BarItem(id: "volume.up", kind: .button(.keystroke(keyCode: 0, modifiers: [])))
        #expect(BarItemText.shownTitle(for: item, hasSymbol: false) == "volume.up")
    }

    /// Input: a button item with the id "mute", no title, and a symbol the system knows. Expected: the title is empty.
    /// Why: an icon-only button shows its symbol alone, so the id must not be drawn beside the symbol.
    @Test("an item with a symbol and no title shows no title, so its symbol stands alone")
    func noTitleWithASymbol() {
        let item = BarItem(id: "mute", kind: .button(.keystroke(keyCode: 0, modifiers: [])))
        #expect(BarItemText.shownTitle(for: item, hasSymbol: true) == "")
    }

    /// Input: an item titled "Volume", asked once with a symbol and once without. Expected: "Volume" both times. Why:
    /// the title the user gave the item is the name the button shows, whether or not the button also has an icon.
    @Test("an item with a title shows that title, with or without a symbol")
    func titleIsShownWithOrWithoutASymbol() {
        let item = BarItem(
            id: "volume", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Volume")
        #expect(BarItemText.shownTitle(for: item, hasSymbol: true) == "Volume")
        #expect(BarItemText.shownTitle(for: item, hasSymbol: false) == "Volume")
    }

    /// Input: an item titled "Volume" with the id "volume". Expected: its words are "Volume". Why: the words
    /// are the name a hover and VoiceOver give, and a title the user set is that name.
    @Test("the words of a titled item are its title")
    func titleIsTheWords() {
        let item = BarItem(
            id: "volume", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Volume")
        #expect(BarItemText.words(for: item) == "Volume")
    }

    /// Input: an item with no title and the id "very.long.identifier.for.a.button". Expected: its words are the
    /// whole id. Why: when the bar cuts a title short, the tooltip gives the full text, and an item with no title
    /// draws its id, so the id is the full text the tooltip must offer.
    @Test("the words of an item with no title are its whole id, so a cut id can be offered in full")
    func idIsTheWordsWithNoTitle() {
        let item = BarItem(
            id: "very.long.identifier.for.a.button", kind: .button(.keystroke(keyCode: 0, modifiers: [])))
        #expect(BarItemText.words(for: item) == "very.long.identifier.for.a.button")
    }
}
