import Testing

@testable import TouchbaraCore

/// The words of each app command button among a list of items, keyed by item id. The bar gives its buttons these words,
/// and the Edit Bar popup gives its tiles the same ones, so a tile and a button say the same thing.
@Suite("Words of the app command buttons among a list of items")
struct AppCommandWordsForItemsTests {
    /// A Split Right item under `id`, as a group holds it, with the preset button of that name.
    private static func splitRight(id: String = "app.herdr.split-right") -> BarItem {
        BarItem(id: id, kind: .button(.appCommand(button: "app.herdr.split-right")))
    }

    /// Input: a Split Right item under its preset id, and a spacer. Expected: one entry, the preset id mapped to
    /// "Split side by side in Herdr", and nothing for the spacer. Why: the words are keyed by item id, which is how
    /// the bar looks up a button's words, and only an app command button has words.
    @Test("each app command item gets its words, keyed by its id, and other items get none")
    func appCommandItemGetsItsWords() {
        let words = AppCommandPresentation.words(for: [
            Self.splitRight(), BarItem(id: "spacer-1", kind: .spacer)
        ])
        #expect(words == ["app.herdr.split-right": "Split side by side in Herdr"])
    }

    /// Input: a Split Right item under a copy's id, "app.herdr.split-right-2". Expected: the entry is keyed by that
    /// copy's id, and its text is the one `AppCommandPresentation.help(for:)` gives the same item. Why: a copy is a
    /// button of its own on the bar, and its tooltip must match the tooltip the single rule gives.
    @Test("the words are keyed by the item's own id and match the single-item rule")
    func wordsMatchTheSingleItemRule() {
        let copy = Self.splitRight(id: "app.herdr.split-right-2")
        let words = AppCommandPresentation.words(for: [copy])
        #expect(words["app.herdr.split-right-2"] == AppCommandPresentation.help(for: copy))
        #expect(words.count == 1)
    }

    /// Input: an app command for "app.herdr.unknown", which no preset holds. Expected: no entry. Why: with no preset
    /// there is no help to say, so the tile keeps the words it already has.
    @Test("an app command whose preset is not known gets no words")
    func unknownPresetGetsNoWords() {
        let item = BarItem(id: "app.herdr.unknown", kind: .button(.appCommand(button: "app.herdr.unknown")))
        #expect(AppCommandPresentation.words(for: [item]).isEmpty)
    }

    /// Input: a plain button that types text, and a list with no items. Expected: no entries in either case. Why: the
    /// words of the other buttons come from the bar's own labels, so this rule leaves them alone.
    @Test("a button that is not an app command, and an empty list, get no words")
    func otherItemsAndEmptyListGetNoWords() {
        let typed = BarItem(
            id: "typed", kind: .button(.typeText("hello")), title: "Hello", symbol: "text.cursor")
        #expect(AppCommandPresentation.words(for: [typed]).isEmpty)
        #expect(AppCommandPresentation.words(for: []).isEmpty)
    }
}
