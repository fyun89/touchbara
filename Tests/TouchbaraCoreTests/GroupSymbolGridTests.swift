import Testing

@testable import TouchbaraCore

/// The four arrow steps the grid takes, in the order the tests walk them.
private let steps: [GroupSymbolStep] = [.leftArrow, .rightArrow, .upArrow, .downArrow]

/// The tile the mark is on after `step` from `index`, given as the grid answers it.
private func moved(_ index: Int?, _ step: GroupSymbolStep) -> Int? {
    GroupSymbolGrid.moved(from: index, by: step)
}

/// The key the grid makes of the key code `keyCode`, or nil when the grid makes none of it.
private func key(_ keyCode: UInt16) -> GroupSymbolKey? {
    GroupSymbolKeyRule.key(forKeyCode: keyCode)
}

/// Mac virtual key codes (HIToolbox Events.h) that the tests press.
private let returnKey: UInt16 = 36
private let keypadEnterKey: UInt16 = 76
private let leftArrowKey: UInt16 = 123
private let rightArrowKey: UInt16 = 124
private let downArrowKey: UInt16 = 125
private let upArrowKey: UInt16 = 126

/// The icon grid of a group: the tile of each symbol, where an arrow moves the mark, which key
/// chooses, and the words each tile speaks.
@Suite("The group icon grid: tiles, arrow moves, keys and words")
struct GroupSymbolGridTests {
    /// Input: the first and the last symbol of `GroupSymbols.all`. Expected: tile 0, then the last tile.
    /// Why: the grid takes its tiles in the order `GroupSymbols.all` gives them.
    @Test("the first and the last symbol are the first and the last tile")
    func firstAndLastSymbolAreTheEnds() {
        #expect(GroupSymbols.all.first.flatMap(GroupSymbolGrid.index(of:)) == 0)
        #expect(GroupSymbols.all.last.flatMap(GroupSymbolGrid.index(of:)) == GroupSymbols.all.count - 1)
    }

    /// Input: every symbol of `GroupSymbols.all`, in order. Expected: each one is found on its own place
    /// in the list. Why: the grid marks and chooses by tile, so a symbol must always answer with the tile
    /// the grid draws it on.
    @Test("every offered symbol is found on its own tile")
    func everySymbolIsFoundOnItsTile() {
        for (place, symbol) in GroupSymbols.all.enumerated() {
            #expect(GroupSymbolGrid.index(of: symbol) == place, "\(symbol)")
        }
    }

    /// Input: "no.such.symbol", the empty text, and " keyboard" with a leading space. Expected: nil for
    /// each. Why: a symbol the grid does not offer has no tile, so an unknown icon marks nothing when the
    /// popover opens.
    @Test("a symbol the grid does not offer has no tile")
    func unknownSymbolHasNoTile() {
        #expect(GroupSymbolGrid.index(of: "no.such.symbol") == nil)
        #expect(GroupSymbolGrid.index(of: "") == nil)
        #expect(GroupSymbolGrid.index(of: " keyboard") == nil)
    }

    /// Input: no mark yet, then each of the four arrows. Expected: every arrow marks the first tile. Why:
    /// the first arrow press starts the keyboard path at the top left, so the grid never answers with no
    /// tile at all.
    @Test("with no mark, any arrow marks the first tile")
    func anyArrowMarksTheFirstTileWithNoMark() {
        for step in steps {
            #expect(moved(nil, step) == 0, "\(step)")
        }
    }

    /// Input: tile 0 with the right arrow, tile 1 with the left arrow, tile 0 with the down arrow, and tile
    /// 6 with the up arrow. Expected: 1, 0, 6 and 0. Why: an arrow moves the mark one tile in its
    /// direction, with six tiles to a row.
    @Test("an arrow moves the mark one tile in its direction")
    func arrowMovesOneTile() {
        #expect(moved(0, .rightArrow) == 1)
        #expect(moved(1, .leftArrow) == 0)
        #expect(moved(0, .downArrow) == 6)
        #expect(moved(6, .upArrow) == 0)
    }

    /// Input: tile 5, the last of the first row, with the right arrow; tile 0 and tile 6 with the left
    /// arrow; tile 24, the first of the last row, with the left arrow. Expected: every one stays where it
    /// is. Why: the mark does not wrap from one row to the next.
    @Test("a move off the side of a row stays on its tile")
    func sideMovesDoNotWrap() {
        #expect(moved(5, .rightArrow) == 5)
        #expect(moved(0, .leftArrow) == 0)
        #expect(moved(6, .leftArrow) == 6)
        #expect(moved(24, .leftArrow) == 24)
    }

    /// Input: tile 3 with the up arrow, tile 24 with the down arrow, and tile 26 with the down arrow.
    /// Expected: all three stay where they are. Why: the mark does not leave the grid at the top or at the
    /// bottom.
    @Test("a move off the top or the bottom stays on its tile")
    func verticalMovesStayOnTheGrid() {
        #expect(moved(3, .upArrow) == 3)
        #expect(moved(24, .downArrow) == 24)
        #expect(moved(26, .downArrow) == 26)
    }

    /// Input: tile 23, the last tile of the fourth row, with the down arrow; tile 29, the last tile, with
    /// the right arrow. Expected: 29 and 29. Why: a move down reaches the last row when the tile below is
    /// still on the grid, and the last tile has nothing to its right.
    @Test("a move down reaches the last row, and the last tile stays put")
    func moveDownReachesTheLastRow() {
        #expect(moved(23, .downArrow) == 29)
        #expect(moved(29, .rightArrow) == 29)
    }

    /// Input: the grid's column count. Expected: six. Why: the grid shows about thirty symbols, and six
    /// columns hold them in five full rows.
    @Test("the grid has six columns")
    func gridHasSixColumns() {
        #expect(GroupSymbolGrid.columns == 6)
    }

    /// Input: the four arrow key codes, left 123, right 124, down 125 and up 126. Expected: the matching
    /// steps. Why: the grid moves its mark on the arrow keys, which the popover sends it while the grid
    /// has focus.
    @Test("the arrow keys move the mark")
    func arrowKeysMoveTheMark() {
        #expect(key(leftArrowKey) == .move(.leftArrow))
        #expect(key(rightArrowKey) == .move(.rightArrow))
        #expect(key(downArrowKey) == .move(.downArrow))
        #expect(key(upArrowKey) == .move(.upArrow))
    }

    /// Input: Return (36) and the keypad Enter (76). Expected: `.choose`. Why: Return chooses the marked
    /// symbol.
    @Test("Return and the keypad Enter choose the marked symbol")
    func returnChooses() {
        #expect(key(returnKey) == .choose)
        #expect(key(keypadEnterKey) == .choose)
    }

    /// Input: the key codes of Delete (51), Space (49), Escape (53) and the letter a (0). Expected: nil for
    /// each. Why: the grid answers only the keys it uses; Escape closes the popover in the view, not in
    /// this rule.
    @Test("other keys make no grid command")
    func otherKeysMakeNoCommand() {
        for keyCode: UInt16 in [51, 49, 53, 0] {
            #expect(key(keyCode) == nil, "key code \(keyCode)")
        }
    }

    /// Input: "square.grid.2x2", "music.note" and "keyboard". Expected: "Square grid 2x2", "Music note" and
    /// "Keyboard". Why: a tile's accessible name and tooltip read the symbol's words, with a space for each
    /// dot and a capital first letter.
    @Test("a symbol's words are its name with spaces for the dots")
    func symbolWordsReadTheName() {
        #expect(GroupSymbolGrid.label(for: "square.grid.2x2") == "Square grid 2x2")
        #expect(GroupSymbolGrid.label(for: "music.note") == "Music note")
        #expect(GroupSymbolGrid.label(for: "keyboard") == "Keyboard")
    }

    /// Input: the empty symbol name. Expected: the empty words, with no capital and no space. Why: a symbol with no
    /// name gives its tile no words to speak, so the label never shows a stray dot or a crash.
    @Test("a symbol with no name has no words")
    func emptySymbolHasNoWords() {
        #expect(GroupSymbolGrid.label(for: "") == "")
    }

    /// Input: every symbol of `GroupSymbols.all`. Expected: thirty labels, all different, none with a dot,
    /// and each starting with a capital. Why: every tile needs its own accessible name, so VoiceOver can
    /// tell the tiles apart.
    @Test("every tile has words of its own")
    func everyTileHasItsOwnWords() {
        let labels = GroupSymbols.all.map { GroupSymbolGrid.label(for: $0) }
        #expect(Set(labels).count == GroupSymbols.all.count)
        for label in labels {
            #expect(!label.contains("."), "\(label)")
            #expect(label.first?.isUppercase == true, "\(label)")
        }
    }
}
