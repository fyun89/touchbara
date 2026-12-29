import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The one rule that names the items a compact row draws as their icon alone, `AppViewFit.drawsIconAlone`.
/// The compact row and the edit overlays' resize grip both read it, so the grip cannot
/// sit on a button the bar draws at a width the user cannot resize, or hide one the bar can. Items come from the
/// shipped presets and small fixtures, never from a copy of the rule.
@Suite("Which bar items a compact row draws as their icon alone")
struct AppViewFitIconAloneTests {
    /// The width of an item drawn as its icon alone: 2 grid units, which a compact row gives every item it blanks.
    private var iconAloneWidth: ItemWidth {
        .fixed(WidthUnits.width(units: 2))
    }

    /// A keystroke button with the symbol `star`, stored 3 grid units wide, so it differs from its icon-alone form.
    private func iconButton(id: String, title: String = "") -> BarItem {
        BarItem(
            id: id, kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: title, symbol: "star",
            width: .fixed(WidthUnits.width(units: 3)))
    }

    /// Input: a button with a symbol, not kept and not a spacer. Expected: the rule names it. Why: a button that
    /// shows its symbol and keeps no title is the shape the compact row blanks to its icon alone.
    @Test("a button with an icon that is not kept is drawn as its icon alone")
    func anUnkeptIconButtonIsDrawnAsItsIconAlone() {
        #expect(AppViewFit.drawsIconAlone(iconButton(id: "reload"), kept: false))
    }

    /// Input: the same button, listed as kept. Expected: the rule does not name it. Why: a kept button types its
    /// word at every width, so its title and its width stay.
    @Test("a kept button keeps its title, so the rule does not name it")
    func aKeptButtonIsNotDrawnAsItsIconAlone() {
        #expect(!AppViewFit.drawsIconAlone(iconButton(id: "reload", title: "Reload"), kept: true))
    }

    /// Input: a button with a title and no icon source, not kept. Expected: the rule does not name it. Why: with no
    /// icon left, a button blanked to its icon alone would draw nothing, so the compact row leaves it as it is.
    @Test("a button with no icon keeps its title, so the rule does not name it")
    func aButtonWithNoIconIsNotDrawnAsItsIconAlone() {
        let textOnly = BarItem(
            id: "text", kind: .button(.keystroke(keyCode: 0, modifiers: [])), title: "Text",
            width: .fixed(WidthUnits.width(units: 3)))
        #expect(!textOnly.hasIconSource)
        #expect(!AppViewFit.drawsIconAlone(textOnly, kept: false))
    }

    /// Input: a spacer that also carries a symbol, not kept. Expected: the rule does not name it. Why: a spacer is
    /// the one kind the compact row never blanks, even with a symbol, so the spacer check is what decides here.
    @Test("a spacer is never named, even when it carries an icon")
    func aSpacerIsNotDrawnAsItsIconAlone() {
        let spacer = BarItem(
            id: "gap", kind: .spacer, symbol: "star", width: .fixed(WidthUnits.width(units: 1)))
        #expect(
            spacer.hasIconSource, "the spacer has a symbol, so only the spacer check can make the rule false")
        #expect(!AppViewFit.drawsIconAlone(spacer, kept: false))
    }

    /// Input: every shipped preset, drawn as a compact row at width 0 with its kept titles, as a copy of an app is
    /// drawn when its app's view is compact. Expected: each item the rule names comes out with an empty title at the
    /// icon-alone width, and every other item unchanged. Why: the grip rule and the drawn row both read the one rule,
    /// so a compact row that blanks or keeps an item the rule does not name would put the grip on a width the bar
    /// cannot change, or hide it where the bar can.
    @Test("the compact row blanks exactly the items the rule names, for every shipped preset")
    func theCompactRowBlanksExactlyTheItemsTheRuleNames() {
        var blankedCount = 0
        for preset in AppPresets.all {
            let drawn = AppViewFit.row(of: preset.items, keptTitles: preset.keptTitles, width: 0).items
            #expect(drawn.count == preset.items.count, "\(preset.name) keeps every item")
            for (item, shown) in zip(preset.items, drawn) {
                let iconAlone = AppViewFit.drawsIconAlone(item, kept: preset.keptTitles.contains(item.id))
                if iconAlone {
                    blankedCount += 1
                    #expect(
                        shown.title.isEmpty && shown.width == iconAloneWidth,
                        "\(preset.name): \(item.id) is blanked to its icon alone")
                } else {
                    #expect(shown == item, "\(preset.name): \(item.id) keeps its title and width")
                }
            }
        }
        #expect(blankedCount > 0, "the presets hold an icon-only button, so the loop checks the blanking")
    }
}
