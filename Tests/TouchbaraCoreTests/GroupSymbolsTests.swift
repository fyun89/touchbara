import Testing

@testable import TouchbaraCore

/// The characters an SF Symbol name may hold: the lowercase letters a to z, the digits 0 to 9 and dots.
private let symbolNameCharacters: Set<Character> = Set("abcdefghijklmnopqrstuvwxyz0123456789.")

/// The first eight names of the grid, in the order the grid shows them.
private let firstEightSymbols = [
    "square.grid.2x2", "keyboard", "music.note", "star", "hammer", "paintbrush", "globe", "terminal"
]

/// Whether `name` holds no whitespace at all: no space, no tab and no line break.
private func holdsNoWhitespace(_ name: String) -> Bool {
    !name.contains(where: \.isWhitespace)
}

/// Whether `name` holds nothing outside `symbolNameCharacters`, and is not empty, since an empty name names
/// no icon at all.
private func holdsOnlySymbolNameCharacters(_ name: String) -> Bool {
    !name.isEmpty && Set(name).isSubset(of: symbolNameCharacters)
}

/// The SF Symbol names the group picker grid offers, thirty of them, and what each of them must look like.
@Suite("The symbols the group picker grid offers")
struct GroupSymbolsTests {
    /// Input: `GroupSymbols.all`. Expected: 30 names. Why: the picker grid offers thirty icons, so a
    /// shorter or a longer list is not the grid the bar draws.
    @Test("the grid offers thirty symbols")
    func theGridOffersThirtySymbols() {
        #expect(GroupSymbols.all.count == 30, "the grid holds \(GroupSymbols.all.count) symbols")
    }

    /// Input: `GroupSymbols.all`. Expected: every name distinct, `Set(all).count == all.count`. Why: two
    /// tiles of one icon would be the same icon twice in the grid, and the second tile would name a group
    /// the user had already.
    @Test("no symbol occurs twice in the grid")
    func noSymbolOccursTwiceInTheGrid() {
        #expect(Set(GroupSymbols.all).count == GroupSymbols.all.count)
    }

    /// Input: the first eight names of the grid. Expected: `square.grid.2x2`, `keyboard`, `music.note`,
    /// `star`, `hammer`, `paintbrush`, `globe` and `terminal`, in that order. Why: those eight are the
    /// tiles shown before the grid scrolls, so their order is the order the user sees.
    @Test("the first eight symbols come in a fixed order")
    func theFirstEightSymbolsComeInAFixedOrder() {
        #expect(Array(GroupSymbols.all.prefix(8)) == firstEightSymbols)
    }

    /// Input: `BarGroup.defaultSymbol` and the symbols of both prebuilt groups, that is
    /// `PrebuiltGroups.all.map(\.symbol)`. Expected: each of them is in the grid. Why: a group's own icon
    /// has to be selectable in the grid, so an icon a group already shows can be chosen for it.
    @Test("the default icon and both prebuilt icons are in the grid")
    func theDefaultIconAndBothPrebuiltIconsAreInTheGrid() {
        let shown = [BarGroup.defaultSymbol] + PrebuiltGroups.all.map(\.symbol)
        for symbol in shown {
            #expect(GroupSymbols.all.contains(symbol), "'\(symbol)' is not in the grid")
        }
    }

    /// Input: every name of the grid. Expected: no empty name, no whitespace anywhere, only lowercase
    /// letters a to z, digits and dots, and `GroupIcon.candidates(for: name).first == name` for each one.
    /// Why: a name the icon rule would rewrite is a name the bar never draws as given, and a name with
    /// spaces or capitals is no SF Symbol the system knows.
    @Test("every grid name is clean and is tried first for its own icon")
    func everyGridNameIsCleanAndIsTriedFirst() {
        for name in GroupSymbols.all {
            #expect(name.isEmpty == false, "'\(name)' is empty")
            #expect(holdsNoWhitespace(name), "'\(name)' holds whitespace")
            #expect(holdsOnlySymbolNameCharacters(name), "'\(name)' is not a to z, digit or dot name")
            #expect(GroupIcon.candidates(for: name).first == name, "'\(name)' is not tried first")
        }
    }
}
