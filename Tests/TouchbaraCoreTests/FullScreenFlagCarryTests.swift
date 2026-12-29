import Testing

@testable import TouchbaraCore

@Suite("Full screen flag carry: the last readable flag is kept for one tick")
struct FullScreenFlagCarryTests {
    @Test("a readable flag is returned as it is")
    func readableFlagIsReturned() {
        // Input: a true flag, then a false flag, both readable. Expected: true, then false.
        var carry = FullScreenFlagCarry()
        #expect(carry.resolve(true) == true)
        #expect(carry.resolve(false) == false)
    }

    @Test("an unreadable flag with no earlier readable flag stays unreadable")
    func unreadableFlagWithNothingBeforeIsNil() {
        // Input: an unreadable flag as the first read. Expected: nil.
        var carry = FullScreenFlagCarry()
        #expect(carry.resolve(nil) == nil)
    }

    @Test("an unreadable flag right after a readable true returns that true")
    func lastReadableFlagCarriesOneTick() {
        // Input: a true flag, then an unreadable one. Expected: true for both ticks.
        var carry = FullScreenFlagCarry()
        #expect(carry.resolve(true) == true)
        #expect(carry.resolve(nil) == true)
    }

    @Test("the carried flag is used for one tick only")
    func carryEndsAfterOneTick() {
        // Input: a true flag, then two unreadable ones. Expected: true, then true for the carried tick, then nil.
        var carry = FullScreenFlagCarry()
        #expect(carry.resolve(true) == true)
        #expect(carry.resolve(nil) == true)
        #expect(carry.resolve(nil) == nil)
    }

    @Test("a readable flag after a carry replaces the carried one")
    func newReadableFlagReplacesTheCarry() {
        // Input: a true flag, an unreadable tick, a false flag, an unreadable tick. Expected: true, true, false, false.
        var carry = FullScreenFlagCarry()
        #expect(carry.resolve(true) == true)
        #expect(carry.resolve(nil) == true)
        #expect(carry.resolve(false) == false)
        #expect(carry.resolve(nil) == false)
    }
}
