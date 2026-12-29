import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The reservation planner when the bar is drawn at a scaled height. A narrow display draws the bar smaller, so the
/// row it reserves can be shorter than the 40 point row of a saved record. Each test states its input, the step it
/// expects and why that step is right.
@Suite("Reservation planner at a scaled bar height")
struct ReservationScaledPlannerTests {
    static func plan(
        _ current: DockRect, record: ReservationRecord? = nil, barHeight: CGFloat,
        environment: DockEnvironment = ReservationFixtures.bottom
    ) -> ReservationStep {
        ReservationPlanner.plan(
            current: current, record: record, barHeight: barHeight, environment: environment)
    }

    @Test("a relaunch with no record saves the Dock's rect and applies a 34 point row")
    func noRecordAppliesScaledRow() {
        // Input: the Dock's own rect, no saved record, a 34 point bar. Expected: the Dock's rect is saved as the
        // original and the 34 point row is applied, so a narrow display reserves a short row from the first launch.
        let applied = ReservationScaledFixtures.applied34
        let step = Self.plan(ReservationFixtures.original, barHeight: 34)
        #expect(step == .saveAndApply(original: ReservationFixtures.original, applied: applied))
    }

    @Test("a 40 point row that shrinks to 34 points is rebuilt from the saved original")
    func ownRowShrinksFromSavedOriginal() {
        // Input: the 40 point row with its saved record, a 34 point bar. Expected: the row is rebuilt from the saved
        // original at 34 points. The original stays the Dock's own rect, so the row never stacks on the old one.
        let applied = ReservationScaledFixtures.applied34
        let step = Self.plan(
            ReservationFixtures.applied, record: ReservationFixtures.savedRecord, barHeight: 34)
        #expect(step == .reapply(original: ReservationFixtures.original, applied: applied))
    }

    @Test("a 34 point row that grows back to 40 points is rebuilt from the same saved original")
    func ownRowGrowsBackFromSavedOriginal() {
        // Input: the 34 point row with a record saved at 34 points, a 40 point bar. Expected: the 40 point row is
        // rebuilt from the same original, so going down to 34 and back to 40 leaves one row, never two.
        let record = ReservationScaledFixtures.savedRecord34
        let step = Self.plan(ReservationScaledFixtures.applied34, record: record, barHeight: 40)
        #expect(
            step == .reapply(original: ReservationFixtures.original, applied: ReservationFixtures.applied))
    }

    @Test("a row the Dock widened is rebuilt at 34 points on the Dock's own rect at its new width")
    func widenedRowTakesNewHeight() {
        // Input: the 40 point row the Dock widened to 1397 points, its saved record, a 34 point bar. Expected: a
        // re-apply whose original is the Dock's own 63 point rect at 1397 points wide, not the widened row, and whose
        // applied row is 34 points tall at that width. A row left at 40 points would keep the old height after the
        // scale changed, so the rule rebuilds it.
        let step = Self.plan(
            ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord, barHeight: 34
        )
        #expect(
            step
                == .reapply(
                    original: ReservationScaledFixtures.dockOwnWidened,
                    applied: ReservationScaledFixtures.widenedApplied34))
    }

    @Test("a widened row already at the bar's height is left alone")
    func widenedRowAtBarHeightIsLeftAlone() {
        // Input: the 34 point row that the Dock then widened, a record saved at 34 points, a 34 point bar. Expected: no
        // step, because only the width changed and the row already has the bar's height.
        let step = Self.plan(
            ReservationScaledFixtures.widenedApplied34, record: ReservationScaledFixtures.savedRecord34,
            barHeight: 34)
        #expect(step == .none)
    }

    @Test("with auto-hide on, a widened row is left alone at a new height")
    func widenedRowWithAutohideIsLeftAlone() {
        // Input: the widened 40 point row with its saved record, a 34 point bar, auto-hide on. Expected: no step. The
        // rebuild is for a visible Dock only, so with auto-hide on the row is left as the Dock wrote it.
        let hidden = ReservationFixtures.environment(autohide: true)
        let step = Self.plan(
            ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord,
            barHeight: 34,
            environment: hidden)
        #expect(step == .none)
    }

    @Test("a widened row the bar no longer wants is restored at the Dock's width, not re-applied")
    func widenedRowNotWantedIsRestored() {
        // Input: the widened 40 point row with its saved record, a 34 point bar, the Dock on another display.
        // Expected: restored to the Dock's own rect at its width, as before. A bar that is not wanted gets no new row.
        let otherScreen = ReservationFixtures.environment(onMainScreen: false)
        let step = Self.plan(
            ReservationScaledFixtures.widenedApplied40, record: ReservationFixtures.savedRecord,
            barHeight: 34,
            environment: otherScreen)
        #expect(step == .restore(original: ReservationScaledFixtures.dockOwnWidened))
    }

    @Test("an auto-hidden strip at 40 points is reapplied at 34 points from the zero-height original")
    func stripFollowsNewHeight() {
        // Input: the 40 point strip with its saved record (a zero-height original), a 34 point bar, auto-hide on.
        // Expected: the strip is rebuilt flush with the bottom edge at 34 points, from the same original.
        let hidden = ReservationFixtures.environment(autohide: true)
        let step = Self.plan(
            ReservationFixtures.hiddenStrip, record: ReservationFixtures.hiddenRecord, barHeight: 34,
            environment: hidden)
        let expected = ReservationStep.reapply(
            original: ReservationFixtures.hiddenOriginal, applied: ReservationScaledFixtures.hiddenStrip34)
        #expect(step == expected)
    }

    @Test(
        "a revealed auto-hidden Dock stays left alone at a new bar height, so it is not taken for the strip")
    func revealedDockStaysLeftAloneAtNewHeight() {
        // Input: a Dock revealed over the 40 point strip, its saved record, a 34 point bar, auto-hide on. Expected: no
        // step. A revealed Dock is not the strip, so it is never rebuilt and never saved as the original.
        let hidden = ReservationFixtures.environment(autohide: true)
        let step = Self.plan(
            ReservationFixtures.revealed, record: ReservationFixtures.hiddenRecord, barHeight: 34,
            environment: hidden)
        #expect(step == .none)
    }
}
