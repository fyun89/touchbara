import Testing

@testable import TouchbaraCore

/// The words of the icon popover: the search field, the kind row, the colour row, and the accessible names of
/// the cells and swatches. The words are written once, in `IconPopoverWords`, and
/// these tests pin them exactly.
@Suite("Icon popover words")
struct IconPopoverWordsTests {
    /// Input: the search field, the no-match line, the colour row's title, and the custom colour button.
    /// Expected: "Search icons", "No icons match.", "Colour" and "Custom…" (with the ellipsis character).
    /// Why: the popover view reads these words, so it shows exactly this text.
    @Test("the search field, the no-match line and the colour row use the words the popover shows")
    func searchAndColourWords() {
        #expect(IconPopoverWords.searchPlaceholder == "Search icons")
        #expect(IconPopoverWords.noMatches == "No icons match.")
        #expect(IconPopoverWords.colourTitle == "Colour")
        #expect(IconPopoverWords.customTitle == "Custom…")
        #expect(IconPopoverWords.customName == "Custom colour")
    }

    /// Input: each kind of the kind row, as the button reads and as VoiceOver names it. Expected: None, App
    /// Icon and Picture… read as "None", "App Icon" and "Picture…", and name "No icon", "App icon" and
    /// "Choose picture". Why: these are the titles and the accessible names of the kind row.
    @Test("the kind row titles and accessible names use the words the popover shows")
    func kindWords() {
        #expect(IconPopoverWords.kindTitle(.noIcon) == "None")
        #expect(IconPopoverWords.kindTitle(.appIcon) == "App Icon")
        #expect(IconPopoverWords.kindTitle(.picture) == "Picture…")
        #expect(IconPopoverWords.kindName(.noIcon) == "No icon")
        #expect(IconPopoverWords.kindName(.appIcon) == "App icon")
        #expect(IconPopoverWords.kindName(.picture) == "Choose picture")
    }

    /// Input: a swatch not chosen and the same swatch chosen. Expected: "Blue", then "Blue, selected". Why: a
    /// chosen swatch reads "<colour name>, selected" and any other by its colour name.
    @Test("a swatch is named by its colour, with 'selected' once it is chosen")
    func swatchNames() {
        let blue = Swatches.all[8]
        #expect(IconPopoverWords.swatchName(blue, isChosen: false) == "Blue")
        #expect(IconPopoverWords.swatchName(blue, isChosen: true) == "Blue, selected")
        #expect(IconPopoverWords.swatchName(Swatches.defaultSwatch, isChosen: false) == "White")
    }

    /// Input: the tile of the preset symbol star, and a symbol no preset holds. Expected: the tile reads as
    /// its preset name, "Star", and the other symbol reads as its own name. Why: a cell is named by its icon
    /// name, which is the readable name of its preset.
    @Test("a tile is named by its preset's readable name")
    func tileNames() {
        #expect(IconPopoverWords.tileName(symbol: "star") == "Star")
        #expect(IconPopoverWords.tileName(symbol: "not.a.preset") == "not.a.preset")
    }

    /// Input: the hard-to-see note of a custom colour. Expected: "This colour is hard to see on the bar.".
    /// Why: this is the sentence the popover shows under the colour row.
    @Test("the low-contrast note uses the sentence the popover shows")
    func lowContrastSentence() {
        #expect(Swatches.hardToSeeText == "This colour is hard to see on the bar.")
    }
}
