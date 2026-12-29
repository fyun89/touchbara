import Testing

@testable import TouchbaraCore

/// What the icon popover holds and answers for one open: the search text and the tile the mark is on, the
/// kind row (None, App Icon, Picture...), and the colour row with its note. Pure, so the popover draws what
/// these rules answer and works nothing out itself.
@Suite("Icon popover state")
struct IconPopoverStateTests {
    /// Input: a popover opened on the preset icon star. Expected: the mark is on star, so the arrow
    /// keys start there. Why: the popover marks the icon the button already has, as the group icon
    /// grid marks its current symbol.
    @Test("the mark starts on the current preset icon")
    func markStartsOnTheCurrentIcon() {
        let state = IconPopoverState(current: .symbol("star"))
        #expect(state.markedSymbol == "star")
        #expect(state.markedIcon == .symbol("star"))
    }

    /// Input: popovers opened on an app icon, on a picture, on no icon, and on a symbol that no preset
    /// holds. Expected: no tile is marked. Why: a mark only ever stands on a tile the grid offers, so
    /// Return can only choose a preset.
    @Test("no tile is marked for an app icon, a picture, no icon or a symbol that is no preset")
    func noMarkWithoutAPresetTile() {
        #expect(IconPopoverState(current: .appIcon).markedSymbol == nil)
        #expect(IconPopoverState(current: .picture("button-x-1a2b3c4d.png")).markedSymbol == nil)
        #expect(IconPopoverState(current: .noIcon).markedSymbol == nil)
        #expect(IconPopoverState(current: .symbol("not.a.preset")).markedSymbol == nil)
    }

    /// Input: a popover with no mark, given a step to the right. Expected: the mark lands on the first
    /// tile of the grid. Why: Down from the search field enters the grid on its first tile when no tile
    /// is marked yet.
    @Test("the first step with no mark marks the first tile")
    func firstStepMarksTheFirstTile() {
        var state = IconPopoverState(current: .noIcon)
        state.move(.rightArrow)
        #expect(state.markedSymbol == IconGrid.rows(matching: "").first?.first?.symbol)
    }

    /// Input: the mark on star, then a search for star. Expected: the mark stays on star. Why: the mark
    /// holds its icon while the search still shows it, so a longer word does not lose the place.
    @Test("a search keeps the mark when its icon still matches")
    func searchKeepsAMarkThatStillMatches() {
        var state = IconPopoverState(current: .symbol("star"))
        state.setQuery("star")
        #expect(state.markedSymbol == "star")
    }

    /// Input: the mark on star, then a search for clock, which star does not match. Expected: the mark
    /// goes. Why: a mark on a tile the grid no longer shows would choose an icon the user cannot see.
    @Test("a search drops the mark when its icon no longer matches")
    func searchDropsAMarkThatNoLongerMatches() {
        var state = IconPopoverState(current: .symbol("star"))
        state.setQuery("clock")
        #expect(state.markedSymbol == nil)
        #expect(state.markedIcon == nil)
    }

    /// Input: a search for a word no icon has, then the search cleared. Expected: "No icons match." shows and
    /// the rows are empty while nothing matches, and the grid returns when the search is cleared. Why: a
    /// search with no match shows that one line.
    @Test("a search with no match shows the note and no rows, and clearing it brings the grid back")
    func noMatchShowsTheNote() {
        var state = IconPopoverState(current: .noIcon)
        state.setQuery("zzqqxx")
        #expect(state.showsNoMatch)
        #expect(state.rows.isEmpty)
        state.setQuery("")
        #expect(!state.showsNoMatch)
        #expect(!state.rows.isEmpty)
    }

    /// Input: the search clo. Expected: the grid holds clock and cloud, and not star. Why: the search filters
    /// live by name and search words, so the grid shows the matches only.
    @Test("a search for clo shows the clock and cloud icons")
    func searchFiltersLive() {
        var state = IconPopoverState(current: .noIcon)
        state.setQuery("clo")
        let symbols = state.rows.flatMap { $0 }.map(\.symbol)
        #expect(symbols.contains("clock"))
        #expect(symbols.contains("cloud"))
        #expect(!symbols.contains("star"))
    }

    /// Input: the kind row for each kind of button. Expected: Open App offers None, App Icon and Picture...,
    /// and every other kind offers None and Picture.... Why: App Icon belongs to Open App only.
    @Test("the kind row offers App Icon for Open App only")
    func kindRowPerType() {
        #expect(IconPopoverRules.kinds(for: .openApp) == [.noIcon, .appIcon, .picture])
        #expect(IconPopoverRules.kinds(for: .openWebsite) == [.noIcon, .picture])
        #expect(IconPopoverRules.kinds(for: .sendShortcut) == [.noIcon, .picture])
        #expect(IconPopoverRules.kinds(for: .runScript) == [.noIcon, .picture])
    }

    /// Input: each kind of icon the draft can hold. Expected: a symbol leaves the kind row with nothing
    /// chosen, and the other icons choose their own entry. Why: the kind row names the icon kinds only,
    /// so a preset symbol is chosen in the grid, not in the kind row.
    @Test("the kind row shows the chosen kind for an icon that is not a symbol")
    func chosenKindOfEachIcon() {
        #expect(IconPopoverRules.chosenKind(for: .noIcon) == .noIcon)
        #expect(IconPopoverRules.chosenKind(for: .appIcon) == .appIcon)
        #expect(IconPopoverRules.chosenKind(for: .picture("button-x-1a2b3c4d.png")) == .picture)
        #expect(IconPopoverRules.chosenKind(for: .symbol("star")) == nil)
    }

    /// Input: each kind of icon the draft can hold. Expected: the colour row is enabled for no icon and for a
    /// symbol, and disabled for an app icon and a picture. Why: a colour belongs to a symbol only, so the row
    /// is off for an app icon or a picture.
    @Test("the colour row is disabled for an app icon or a picture only")
    func colourRowEnablement() {
        #expect(IconPopoverRules.colourRowEnabled(for: .noIcon))
        #expect(IconPopoverRules.colourRowEnabled(for: .symbol("star")))
        #expect(!IconPopoverRules.colourRowEnabled(for: .appIcon))
        #expect(!IconPopoverRules.colourRowEnabled(for: .picture("button-x-1a2b3c4d.png")))
    }

    /// Input: no colour set, the red swatch, and a custom colour that is no swatch. Expected: White is chosen
    /// by default, the red swatch is chosen as itself, and the custom colour is chosen as a custom colour.
    /// Why: White is chosen first, and a colour the user picked shows as custom.
    @Test("the colour row shows White by default, the matching swatch, or a custom colour")
    func colourSelectionOfAColour() {
        #expect(IconPopoverRules.colourSelection(for: nil) == .swatch(Swatches.defaultSwatch))
        #expect(IconPopoverRules.colourSelection(for: Self.red) == .swatch(Swatches.all[2]))
        #expect(IconPopoverRules.colourSelection(for: Self.dark) == .custom(Self.dark))
    }

    /// Input: a custom colour #404040 on a symbol, the same colour on an app icon and on a picture, and the
    /// red swatch on a symbol. Expected: the symbol with #404040 shows the hard-to-see note, the app icon and
    /// the picture show none (no colour is drawn), and the swatch shows none. Why: the note is shown for a
    /// custom colour under 3 to 1 on the bar, where a colour applies.
    @Test("a custom colour under 3 to 1 on the bar shows the note, where a colour applies")
    func lowContrastNote() {
        let picture = ButtonIcon.picture("button-x-1a2b3c4d.png")
        #expect(IconPopoverRules.colourNote(for: Self.dark, icon: .symbol("star")) == Swatches.hardToSeeText)
        #expect(IconPopoverRules.colourNote(for: Self.dark, icon: .appIcon) == nil)
        #expect(IconPopoverRules.colourNote(for: Self.dark, icon: picture) == nil)
        #expect(IconPopoverRules.colourNote(for: Self.red, icon: .symbol("star")) == nil)
        #expect(IconPopoverRules.colourNote(for: nil, icon: .symbol("star")) == nil)
    }

    /// The red of the Red swatch, which passes 3 to 1 on the bar.
    private static let red = HexColor(red: 0xFF, green: 0x45, blue: 0x3A)
    /// A custom colour close to the bar's own fill, which is under 3 to 1 on the bar.
    private static let dark = HexColor(red: 0x40, green: 0x40, blue: 0x40)
}
