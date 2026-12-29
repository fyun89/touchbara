import Testing

@testable import TouchbaraCore

@Suite("Full screen decision: the AXFullScreen flag is read only when the other signals leave it open")
struct FullScreenFlagLazyTests {
    /// Counts the reads of the flag, so a test can tell whether the decision asked for it.
    private final class FlagReadCounter {
        private(set) var reads = 0

        /// Returns `value` as a flag read would, and counts the read.
        func read(_ value: Bool?) -> Bool? {
            reads += 1
            return value
        }
    }

    @Test("the flag is not read when the geometry already covers the display")
    func flagIsNotReadWhenGeometryCovers() {
        // Input: geometry covers, the menu bar signal does not, the flag would be true, Accessibility granted.
        // Expected: true, and the flag is never read.
        let counter = FlagReadCounter()
        let covered = FullScreenDecision.isCovered(
            geometryCovers: true, belowMenuBarCovers: false, axFullScreen: counter.read(true),
            accessibilityGranted: true)
        #expect(covered)
        #expect(counter.reads == 0)
    }

    @Test("the flag is not read when the menu bar signal already covers the display")
    func flagIsNotReadWhenMenuBarCovers() {
        // Input: the menu bar signal covers, geometry does not, the flag would be false, Accessibility granted.
        // Expected: true, and the flag is never read.
        let counter = FlagReadCounter()
        let covered = FullScreenDecision.isCovered(
            geometryCovers: false, belowMenuBarCovers: true, axFullScreen: counter.read(false),
            accessibilityGranted: true)
        #expect(covered)
        #expect(counter.reads == 0)
    }

    @Test("the flag is not read without the Accessibility grant, so no Accessibility call is made")
    func flagIsNotReadWithoutGrant() {
        // Input: neither geometry signal covers, the flag would be true, Accessibility not granted.
        // Expected: false, and the flag is never read.
        let counter = FlagReadCounter()
        let covered = FullScreenDecision.isCovered(
            geometryCovers: false, belowMenuBarCovers: false, axFullScreen: counter.read(true),
            accessibilityGranted: false)
        #expect(!covered)
        #expect(counter.reads == 0)
    }

    @Test("the flag is read once when neither geometry signal covers and Accessibility is granted")
    func flagIsReadOnceWhenNeeded() {
        // Input: neither geometry signal covers, the flag is true, Accessibility granted.
        // Expected: true, after exactly one read.
        let counter = FlagReadCounter()
        let covered = FullScreenDecision.isCovered(
            geometryCovers: false, belowMenuBarCovers: false, axFullScreen: counter.read(true),
            accessibilityGranted: true)
        #expect(covered)
        #expect(counter.reads == 1)
    }
}
