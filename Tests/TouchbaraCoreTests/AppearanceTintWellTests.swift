import Testing

@testable import TouchbaraCore

/// The tint well of the Liquid Glass row takes clicks only while the glass has a tint. "No tint" ticked means no
/// tint and a disabled well, and lifting "No tint" gives the well back with the tint it holds. The Classic
/// style never enables it, whatever tint the config holds.
@Suite("The tint well's enabled state")
struct AppearanceTintWellTests {
    /// A bright blue, a tint the well can hold.
    private static let blue = HexColor(red: 30, green: 144, blue: 255)

    /// A look of `style` with `tint`, at full opacity and with labels on. The classic colour is the default black.
    private static func look(style: Appearance.Style, tint: HexColor?) -> Appearance {
        Appearance(
            style: style, classicColor: Appearance.defaults.classicColor, classicOpacity: 1, glassTint: tint,
            labels: true)
    }

    /// Input: a glass look tinted blue. Expected: enabled. Why: a tint is set, so the well is the control that
    /// changes it. Before the fix the well was enabled only while "No tint" was ticked, the inverse.
    @Test("the tint well is enabled for a glass bar with a tint")
    func tintWellIsEnabledForTintedGlass() {
        #expect(AppearanceRules.tintWellEnabled(Self.look(style: .glass, tint: Self.blue)))
    }

    /// Input: a glass look with no tint, which is what "No tint" ticked means. Expected: disabled. Why: with no tint
    /// there is no colour for the well to change, and the "No tint" checkbox is the control that gives one back.
    @Test("the tint well is disabled for a glass bar with no tint")
    func tintWellIsDisabledWithNoTint() {
        #expect(AppearanceRules.tintWellEnabled(Self.look(style: .glass, tint: nil)) == false)
    }

    /// Input: a classic look, once with a tint held and once without. Expected: disabled both times. Why: the tint
    /// belongs to Liquid Glass, so the Classic style leaves the well off, as it leaves the Liquid Glass row off.
    @Test("the tint well is disabled for a classic bar, tinted or not")
    func tintWellIsDisabledForClassic() {
        #expect(AppearanceRules.tintWellEnabled(Self.look(style: .classic, tint: Self.blue)) == false)
        #expect(AppearanceRules.tintWellEnabled(Self.look(style: .classic, tint: nil)) == false)
    }
}
