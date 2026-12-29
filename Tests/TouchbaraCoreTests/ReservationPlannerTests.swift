import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Reservation planner")
struct ReservationPlannerTests {
    static func plan(
        _ current: DockRect,
        record: ReservationRecord? = nil,
        barHeight: CGFloat = 40,
        environment: DockEnvironment = ReservationFixtures.bottom
    ) -> ReservationStep {
        ReservationPlanner.plan(
            current: current, record: record, barHeight: barHeight, environment: environment)
    }

    @Test("a visible bottom Dock is extended upward and its rect is saved as the original")
    func extendsVisibleBottomDock() {
        let step = ReservationPlannerTests.plan(ReservationFixtures.original)
        #expect(
            step
                == .saveAndApply(
                    original: ReservationFixtures.original, applied: ReservationFixtures.applied))
    }

    @Test("an auto-hidden Dock reserves a full-width strip at the bottom edge")
    func reservesStripWhenAutohidden() {
        let hidden = ReservationFixtures.environment(autohide: true)
        let current = DockRect(rect: CGRect(x: 0, y: 1132, width: 1736, height: 1), reason: 5)
        let strip = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
        #expect(
            ReservationPlannerTests.plan(current, environment: hidden)
                == .saveAndApply(original: current, applied: strip))
    }

    @Test(
        "a Dock on a side or at the top gets no system reservation", arguments: [DockEdge.left, .right, .top])
    func noReservationOffBottom(edge: DockEdge) {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.original, environment: ReservationFixtures.environment(edge: edge))
        #expect(step == .none)
    }

    @Test("a Dock on another display gets no system reservation")
    func noReservationOffMainScreen() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.original,
            environment: ReservationFixtures.environment(onMainScreen: false))
        #expect(step == .none)
    }

    @Test("a rect taller than 200 points is never extended")
    func neverExtendsTallRect() {
        let tall = DockRect(rect: CGRect(x: 0, y: 0, width: 1736, height: 1133), reason: 5)
        #expect(ReservationPlannerTests.plan(tall) == .none)
    }

    @Test("a rect exactly 200 points tall is still extended")
    func extendsRectOfExactlyTwoHundred() {
        let current = DockRect(rect: CGRect(x: 192, y: 933, width: 1352, height: 200), reason: 5)
        let applied = DockRect(rect: CGRect(x: 192, y: 893, width: 1352, height: 240), reason: 5)
        #expect(ReservationPlannerTests.plan(current) == .saveAndApply(original: current, applied: applied))
    }

    @Test("a rect already equal to the applied rect is never extended again")
    func alreadyExtendedIsLeftAlone() {
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.applied, record: ReservationFixtures.savedRecord)
        #expect(step == .none)
    }

    @Test("a rect that already has the row with another width is not saved as the original")
    func rowWithOtherWidthIsNotStored() {
        let widthChanged = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
        let step = ReservationPlannerTests.plan(widthChanged, record: ReservationFixtures.savedRecord)
        #expect(step == .none)
    }

    @Test("a Dock rewrite without the row becomes the new original and is extended again")
    func rewriteBecomesNewOriginal() {
        let rewritten = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
        let reapplied = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
        let step = ReservationPlannerTests.plan(rewritten, record: ReservationFixtures.savedRecord)
        #expect(step == .saveAndApply(original: rewritten, applied: reapplied))
    }

    @Test("a changed bar height is recomputed from the saved original, not from the row")
    func changedBarHeightRecomputesFromOriginal() {
        let taller = DockRect(rect: CGRect(x: 192, y: 1020, width: 1352, height: 113), reason: 5)
        let step = ReservationPlannerTests.plan(
            ReservationFixtures.applied, record: ReservationFixtures.savedRecord, barHeight: 50)
        #expect(step == .reapply(original: ReservationFixtures.original, applied: taller))
    }

    @Test("a Dock moved to a side, or to another display, restores the saved original")
    func restoresWhenReservationNoLongerWanted() {
        let left = ReservationFixtures.environment(edge: .left)
        let otherScreen = ReservationFixtures.environment(onMainScreen: false)
        let extended = ReservationFixtures.applied
        let record = ReservationFixtures.savedRecord
        #expect(
            ReservationPlannerTests.plan(extended, record: record, environment: left)
                == .restore(original: ReservationFixtures.original))
        #expect(
            ReservationPlannerTests.plan(extended, record: record, environment: otherScreen)
                == .restore(original: ReservationFixtures.original))
    }

    @Test("a replaced rect that no longer wants a reservation is forgotten without a write")
    func forgetsReplacedRect() {
        let other = DockRect(rect: CGRect(x: 0, y: 0, width: 100, height: 100), reason: 5)
        let step = ReservationPlannerTests.plan(
            other, record: ReservationFixtures.savedRecord,
            environment: ReservationFixtures.environment(edge: .left))
        #expect(step == .forget)
    }

    @Test("a replaced rect that is too tall is forgotten and not extended")
    func forgetsTallReplacedRect() {
        let tall = DockRect(rect: CGRect(x: 0, y: 0, width: 1736, height: 1133), reason: 5)
        let step = ReservationPlannerTests.plan(tall, record: ReservationFixtures.savedRecord)
        #expect(step == .forget)
    }

    @Test("an auto-hidden strip that is already in place needs no change")
    func stripAlreadyInPlace() {
        let strip = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
        let step = ReservationPlannerTests.plan(
            strip, environment: ReservationFixtures.environment(autohide: true))
        #expect(step == .none)
    }

    @Test("the bar row is the top band of the applied rect, bar height tall")
    func barRowIsTopBand() {
        let row = ReservationPlanner.barRow(applied: ReservationFixtures.applied.rect, barHeight: 40)
        #expect(row == CGRect(x: 192, y: 1030, width: 1352, height: 40))
    }

    @Test("an auto-hidden Dock taller than 200 points is left alone, as a visible one is")
    func neverReservesTallAutohiddenRect() {
        let tall = DockRect(rect: CGRect(x: 0, y: 0, width: 1736, height: 1133), reason: 5)
        let step = ReservationPlannerTests.plan(
            tall, environment: ReservationFixtures.environment(autohide: true))
        #expect(step == .none)
    }

    @Test("a row whose height drifted by a quarter point is still recognised as ours")
    func rowWithDriftedHeightIsKept() {
        let drifted = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103.25), reason: 5)
        #expect(ReservationPlannerTests.plan(drifted, record: ReservationFixtures.savedRecord) == .none)
    }

    @Test("our own rect that drifted by a quarter point is never saved as the original")
    func driftedOwnRectIsNotStored() {
        let drifted = DockRect(rect: CGRect(x: 192, y: 1030, width: 1352, height: 103.25), reason: 5)
        #expect(ReservationPlannerTests.plan(drifted, record: ReservationFixtures.savedRecord) == .none)
    }

    @Test("a replaced rect that already equals the auto-hide strip is not stored as the original")
    func stripIsNotStoredAsOriginal() {
        let strip = DockRect(rect: CGRect(x: 0, y: 1093, width: 1736, height: 40), reason: 5)
        let step = ReservationPlannerTests.plan(
            strip, record: ReservationFixtures.savedRecord,
            environment: ReservationFixtures.environment(autohide: true))
        #expect(step == .none)
    }

    @Test("a row with another width goes back to the Dock's width when the bar is not wanted")
    func rowWithOtherWidthIsRestoredWhenNotWanted() {
        let widthChanged = DockRect(rect: CGRect(x: 169, y: 1030, width: 1397, height: 103), reason: 5)
        let restored = DockRect(rect: CGRect(x: 169, y: 1070, width: 1397, height: 63), reason: 5)
        let step = ReservationPlannerTests.plan(
            widthChanged, record: ReservationFixtures.savedRecord,
            environment: ReservationFixtures.environment(onMainScreen: false))
        #expect(step == .restore(original: restored))
    }
}
