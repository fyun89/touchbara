import Testing

@testable import TouchbaraCore

@Suite("Only the latest reading of the Applications folders lands")
struct LatestReadingTests {
    @Test("a reading that no later reading overtook is accepted when its result comes")
    func acceptsTheLatestReading() {
        // Input: one reading begun. Expected: its own number is accepted, since nothing began after it.
        var latest = LatestReading()
        let first = latest.begin()
        #expect(latest.accepts(first))
    }

    @Test("a reading overtaken by a later one is dropped, so its late result cannot replace the newer apps")
    func dropsAnOvertakenReading() {
        // Input: two readings begun, the second after the first. Expected: the first is refused, the second accepted.
        var latest = LatestReading()
        let first = latest.begin()
        let second = latest.begin()
        #expect(!latest.accepts(first))
        #expect(latest.accepts(second))
    }

    @Test("with no reading begun, no result is accepted")
    func acceptsNothingBeforeAReadingBegins() {
        // Input: a new gate, no reading begun. Expected: number 0 is refused, since no reading is ever numbered 0.
        let latest = LatestReading()
        #expect(!latest.accepts(0))
    }

    @Test("every reading gets a number of its own, counted up from one")
    func numbersReadingsInOrder() {
        // Input: three readings begun in turn. Expected: the numbers are 1, 2 and 3, and the gate holds 3.
        var latest = LatestReading()
        #expect(latest.begin() == 1)
        #expect(latest.begin() == 2)
        #expect(latest.begin() == 3)
        #expect(latest.number == 3)
    }
}
