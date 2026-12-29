import CoreGraphics
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

@Suite("Mini screen window list")
struct MiniScreenWindowListTests {
    @Test("a window is listed after an update that holds it, and not after a later update that does not")
    func updateReplacesTheList() {
        // Input: an update holding window 5, then an update holding only window 6. Expected: window 5 is listed
        // after the first update and not after the second, and window 6 is listed after the second.
        let list = MiniScreenWindowList()
        list.update([MiniScreenFixtures.read(number: 5)])
        #expect(list.isListed(5))
        list.update([MiniScreenFixtures.read(number: 6)])
        #expect(!list.isListed(5))
        #expect(list.isListed(6))
    }

    @Test("a window with no number is never listed, and does not stop the others from being listed")
    func unnumberedWindowIsNeverListed() {
        // Input: an update holding one window with no number and window 5. Expected: window 5 is listed, and no
        // window answers for the number 0, which the unnumbered window must not match.
        let list = MiniScreenWindowList()
        list.update([MiniScreenFixtures.read(number: nil), MiniScreenFixtures.read(number: 5)])
        #expect(list.isListed(5))
        #expect(!list.isListed(0))
    }

    @Test("bounds are found by window number, and a number that is not listed has none")
    func boundsFollowTheNumber() {
        // Input: an update holding window 5 at a given frame. Expected: its bounds are that frame, and window 9,
        // which is not listed, has no bounds.
        let frame = CGRect(x: 10, y: 20, width: 300, height: 200)
        let list = MiniScreenWindowList()
        list.update([MiniScreenFixtures.read(number: 5, bounds: frame)])
        #expect(list.bounds(ofWindow: 5) == frame)
        #expect(list.bounds(ofWindow: 9) == nil)
    }
}
