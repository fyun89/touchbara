import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Focused window full screen flag, judged on the bar's display")
struct FocusedWindowFlagRuleTests {
    /// The built-in panel, 1512 by 982 points, with its top-left corner at the origin.
    static let display = CGRect(x: 0, y: 0, width: 1512, height: 982)

    @Test("a window whose frame cannot be read gives no flag, and its flag is not read")
    func unknownFrameGivesNoFlag() {
        // Input: no frame, and a flag that would read true. Expected: nil, and the flag is never read.
        var reads = 0
        let flag = FocusedWindowFlagRule.flag(frame: nil, display: FocusedWindowFlagRuleTests.display) {
            reads += 1
            return true
        }
        #expect(flag == nil)
        #expect(reads == 0)
    }

    @Test("a window on another display is not full screen here, even when its flag says it is")
    func windowOffTheDisplayGivesFalse() {
        // Input: a window 200 points right of the bar's display, and a flag that would read true. Expected: false, not nil,
        // so a full screen app on another display does not keep the bar hidden. The flag is not read.
        var reads = 0
        let frame = CGRect(x: 1712, y: 100, width: 1200, height: 800)
        let flag = FocusedWindowFlagRule.flag(frame: frame, display: FocusedWindowFlagRuleTests.display) {
            reads += 1
            return true
        }
        #expect(flag == false)
        #expect(reads == 0)
    }

    @Test("a window on the bar's display gives its own flag, including an unreadable one")
    func windowOnTheDisplayReadsItsFlag() {
        // Input: a window on the bar's display, whose flag reads as true, as false, and as unreadable. Expected: the flag as
        // it reads, so true, false and nil.
        let frame = CGRect(x: 0, y: 25, width: 1512, height: 957)
        let display = FocusedWindowFlagRuleTests.display
        let whenTrue = FocusedWindowFlagRule.flag(frame: frame, display: display) { true }
        let whenFalse = FocusedWindowFlagRule.flag(frame: frame, display: display) { false }
        let whenUnreadable = FocusedWindowFlagRule.flag(frame: frame, display: display) { nil }
        #expect(whenTrue == true)
        #expect(whenFalse == false)
        #expect(whenUnreadable == nil)
    }
}
