import Testing

@testable import TouchbaraCore

@Suite("Mini screen visibility")
struct MiniScreenVisibilityTests {
    /// One of the eight combinations of the three inputs, with the answer the rule must give for it.
    struct Combination: Sendable {
        let isEnabled: Bool
        let isShown: Bool
        let isBarHidden: Bool
        let expected: MiniScreenVisibility
    }

    /// The eight combinations. Off, or a hidden bar, gives nothing. Otherwise the panel when the user shows it, and
    /// the notch when the user hid it.
    static let combinations: [Combination] = [
        Combination(isEnabled: false, isShown: false, isBarHidden: false, expected: .nothing),
        Combination(isEnabled: false, isShown: false, isBarHidden: true, expected: .nothing),
        Combination(isEnabled: false, isShown: true, isBarHidden: false, expected: .nothing),
        Combination(isEnabled: false, isShown: true, isBarHidden: true, expected: .nothing),
        Combination(isEnabled: true, isShown: false, isBarHidden: false, expected: .notch),
        Combination(isEnabled: true, isShown: false, isBarHidden: true, expected: .nothing),
        Combination(isEnabled: true, isShown: true, isBarHidden: false, expected: .panel),
        Combination(isEnabled: true, isShown: true, isBarHidden: true, expected: .nothing)
    ]

    @Test(
        "the mini screen shows the panel, the notch or nothing for each of the eight combinations",
        arguments: MiniScreenVisibilityTests.combinations)
    func visibilityForEachCombination(_ combination: Combination) {
        // Input: one combination of enabled, shown and bar hidden. Expected: the answer in the table above, so a bar
        // that is hidden (full screen, lid closed, mirrored) takes the panel and the notch with it, and turning the
        // mini screen off removes both.
        let visibility = MiniScreenVisibility.resolve(
            isEnabled: combination.isEnabled, isShown: combination.isShown,
            isBarHidden: combination.isBarHidden)
        #expect(visibility == combination.expected)
    }
}
