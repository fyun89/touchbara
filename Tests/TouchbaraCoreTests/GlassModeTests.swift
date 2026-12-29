import Testing

@testable import TouchbaraCore

/// Which look the glass part of the Appearance tab offers: the tint selector or a flat tinted fill. Every
/// combination of the style of the bar and the tint selector is spelled out here.
@Suite("Glass mode")
struct GlassModeTests {
    /// Input: the classic style with the tint selector available. Expected: `.classic`. Why: the selector is
    /// about glass, so a classic bar ignores it.
    @Test("a classic bar is classic with the selector available")
    func classicWithSelector() {
        #expect(GlassMode.resolve(style: .classic, selectorAvailable: true) == .classic)
    }

    /// Input: the classic style without the tint selector. Expected: `.classic`. Why: the classic look does not
    /// depend on the selector at all, so both of its cases give the same answer.
    @Test("a classic bar is classic without the selector")
    func classicWithoutSelector() {
        #expect(GlassMode.resolve(style: .classic, selectorAvailable: false) == .classic)
    }

    /// Input: the glass style with the tint selector available. Expected: `.glass`. Why: the bar shows the tint
    /// picker and the tint it offers.
    @Test("glass with the selector available is glass")
    func glassWithSelector() {
        #expect(GlassMode.resolve(style: .glass, selectorAvailable: true) == .glass)
    }

    /// Input: the glass style without the tint selector. Expected: `.flatTint`. Why: the bar still shows a
    /// translucent tinted fill, so the look is a flat tint and the missing selector is only logged.
    @Test("glass without the selector is a flat tint")
    func glassWithoutSelector() {
        #expect(GlassMode.resolve(style: .glass, selectorAvailable: false) == .flatTint)
    }
}
