import Testing

@testable import TouchbaraCore

/// The name the group switch draws on the bar with the labels on or off. The labels setting hides the
/// switch's name too, as it hides the title of every other button, when the system knows the switch's
/// symbol. The tooltip and the accessible name keep the whole name either way.
@Suite("The name the group switch draws with the labels on or off")
struct GroupSwitchLabelsTests {
    /// The look of the media keys group: the name "Media Keys" and the tooltip "Switch to Media Keys".
    static let mediaKeys = GroupSwitchLook(target: PrebuiltGroups.mediaKeys)

    /// Input: labels on, and the symbol known to the system. Expected: "Media Keys", the whole name.
    /// Why: with the labels on the switch shows its name beside its icon, as it always has.
    @Test("with the labels on the switch draws its whole name beside a known symbol")
    func labelsOnDrawsTheNameWithKnownSymbol() {
        #expect(Self.mediaKeys.drawnTitle(labelsOn: true, symbolKnown: true) == "Media Keys")
    }

    /// Input: labels on, and a symbol the system does not know. Expected: "Media Keys".
    /// Why: the labels on keep the name whatever the symbol, so the switch never loses its words.
    @Test("with the labels on the switch draws its name even when the system does not know its symbol")
    func labelsOnDrawsTheNameWithUnknownSymbol() {
        #expect(Self.mediaKeys.drawnTitle(labelsOn: true, symbolKnown: false) == "Media Keys")
    }

    /// Input: labels off, and the symbol known to the system. Expected: "", so the button draws its icon alone.
    /// Why: the labels setting hides the switch's name too, and the icon is then its label,
    /// as it is on every other button.
    @Test("with the labels off the switch draws no name beside a known symbol, so its icon shows alone")
    func labelsOffHidesTheNameWithKnownSymbol() {
        #expect(Self.mediaKeys.drawnTitle(labelsOn: false, symbolKnown: true) == "")
    }

    /// Input: labels off, and a symbol the system does not know. Expected: "Media Keys".
    /// Why: a button without a known symbol keeps its title, since the title is then its only label.
    /// The switch does the same.
    @Test("with the labels off the switch keeps its name when the system does not know its symbol")
    func labelsOffKeepsTheNameWithUnknownSymbol() {
        #expect(Self.mediaKeys.drawnTitle(labelsOn: false, symbolKnown: false) == "Media Keys")
    }

    /// Input: the media keys look with the labels off and its symbol known, so it draws no name.
    /// Expected: the tooltip and the accessible name still read "Switch to Media Keys".
    /// Why: a hidden name must not leave the switch without its words for the hover and for VoiceOver.
    @Test("with the labels off the tooltip and the accessible name keep the whole name")
    func labelsOffKeepsTooltipAndAccessibleName() {
        #expect(Self.mediaKeys.drawnTitle(labelsOn: false, symbolKnown: true) == "")
        #expect(Self.mediaKeys.tooltip == "Switch to Media Keys")
        #expect(Self.mediaKeys.accessibilityLabel == "Switch to Media Keys")
    }

    /// Input: a group named "Visual Studio Code Tools", the longest name a config allows, with the labels
    /// off and a known symbol. Expected: "", and the tooltip holds all 24 characters.
    /// Why: the name is hidden whole, never cut to a piece on the bar, so the tooltip keeps the full name.
    @Test("a 24 character name is hidden whole with the labels off and kept whole in the tooltip")
    func longNameIsHiddenWholeWithLabelsOff() {
        let tools = BarGroup(id: GroupID("tools")!, name: "Visual Studio Code Tools", items: [])
        let look = GroupSwitchLook(target: tools)
        #expect(look.drawnTitle(labelsOn: false, symbolKnown: true) == "")
        #expect(look.tooltip == "Switch to Visual Studio Code Tools")
    }

    /// Input: each pair of labels on or off and symbol known or not, for the media keys look.
    /// Expected: the same answer as `AppearanceRules.showsTitle` for that pair, the name or nothing.
    /// Why: the switch follows the one rule every other button follows, so the two cannot drift apart.
    @Test("the switch follows the same rule as the title of every other button")
    func followsTheRuleOfOtherButtons() {
        for labelsOn in [true, false] {
            for symbolKnown in [true, false] {
                let shown = AppearanceRules.showsTitle(symbolKnown: symbolKnown, labelsOn: labelsOn)
                let expected = shown ? Self.mediaKeys.title : ""
                #expect(Self.mediaKeys.drawnTitle(labelsOn: labelsOn, symbolKnown: symbolKnown) == expected)
            }
        }
    }
}
