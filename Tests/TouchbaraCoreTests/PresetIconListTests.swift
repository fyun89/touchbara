import Testing

@testable import TouchbaraCore

@Suite("Preset icon list")
struct PresetIconListTests {
    /// Input: the preset icon list. Expected: between 160 and 240 icons. Why: the icon popover offers a set large
    /// enough to choose from and small enough to scan.
    @Test("the list holds between 160 and 240 icons")
    func countIsInTheSpecRange() {
        #expect((160...240).contains(PresetIcons.all.count), "the list holds \(PresetIcons.all.count)")
    }

    /// Input: the SF Symbol name of every icon. Expected: no name appears twice. Why: a repeated name would show twice
    /// in the popover, and two cells would stand for the same icon.
    @Test("no symbol name appears twice")
    func symbolNamesAreUnique() {
        let symbols = PresetIcons.all.map(\.symbol)
        #expect(Set(symbols).count == symbols.count)
    }

    /// Input: the readable name of every icon. Expected: no name appears twice. Why: a cell is read aloud by its name,
    /// so two cells with one name could not be told apart by anything but their picture.
    @Test("no readable name appears twice")
    func readableNamesAreUnique() {
        let names = PresetIcons.all.map(\.name)
        #expect(Set(names).count == names.count)
    }

    /// Input: the ten categories in their declared order. Expected: General, Apps and windows, Web and talk, Files,
    /// Time and calendar, Media, Devices, Tools and code, Arrows and actions, Weather and places. Why: the popover
    /// shows these headings in this order.
    @Test("the ten categories are the ones the popover shows, in order")
    func categoriesAreTheTenInOrder() {
        let titles = PresetIconCategory.allCases.map(\.title)
        #expect(
            titles == [
                "General", "Apps and windows", "Web and talk", "Files", "Time and calendar",
                "Media", "Devices", "Tools and code", "Arrows and actions", "Weather and places"
            ])
    }

    /// Input: the icons of each category. Expected: every category holds 8 or more icons. Why: a heading with only a
    /// handful of icons is too thin to scan, and a nearly empty category points to a mistake in the list.
    @Test("every category holds 8 or more icons")
    func everyCategoryHoldsEightOrMore() {
        for category in PresetIconCategory.allCases {
            let count = PresetIcons.all.filter { $0.category == category }.count
            #expect(count >= 8, "\(category.title) holds \(count)")
        }
    }

    /// Input: every icon. Expected: a readable name and at least one search word. Why: the popover shows the name, and
    /// search matches by name and words, so an icon with neither could not be found by a user.
    @Test("every icon has a readable name and at least one search word")
    func everyIconHasANameAndAWord() {
        for icon in PresetIcons.all {
            #expect(!icon.name.isEmpty, "\(icon.symbol) has no readable name")
            #expect(!icon.words.isEmpty, "\(icon.symbol) has no search words")
        }
    }

    /// Input: the list in its declared order. Expected: the icons of each category are one block, in the category
    /// order. Why: the popover draws one heading per category, so a category split across the list would give two
    /// headings for one name.
    @Test("the icons of each category are one block in category order")
    func categoriesAreContiguousBlocks() {
        let categories = PresetIcons.all.map(\.category)
        var seen: [PresetIconCategory] = []
        for category in categories where seen.last != category {
            #expect(!seen.contains(category), "\(category.title) appears in two blocks")
            seen.append(category)
        }
        #expect(seen == PresetIconCategory.allCases)
    }
}
