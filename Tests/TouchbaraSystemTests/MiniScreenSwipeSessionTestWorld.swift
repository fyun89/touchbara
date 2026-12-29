// Shared fakes for the mini screen swipe session tests: the sink, the window list, the scheduler and one trace that
// records them in order. Internal, not private, so the suites in the sibling files use the same world.
import CoreGraphics
import Foundation
import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

let target = MiniScreenTarget(windowNumber: 42, ownerPID: 99)
let spot = CGPoint(x: 120, y: 301)
let display = CGRect(x: 0, y: 0, width: 1736, height: 1133)

/// The test world: the session's sink, window list and scheduler, in one trace.
/// Every post is recorded in order, and a scheduled wait or coast frame runs only when a test runs it.
final class Trace: EventSink, WindowListing, DelayScheduling, MiniScreenClock {
    private(set) var entries: [String] = []
    private(set) var events: [CGEvent] = []
    private(set) var requestedDelays: [TimeInterval] = []
    private var waiting: [() -> Void] = []
    var listed: Set<CGWindowID>
    /// The time the clock reports. A test sets it, so a lift is measured at the time the test chose.
    var time: TimeInterval = 0

    init(listed: Set<CGWindowID>) { self.listed = listed }

    func post(_ event: CGEvent) {
        events.append(event)
        entries.append(Self.describe(event))
    }

    func isListed(_ windowNumber: CGWindowID) -> Bool { listed.contains(windowNumber) }

    func now() -> TimeInterval { time }

    func runAfter(_ seconds: TimeInterval, _ work: @escaping () -> Void) {
        requestedDelays.append(seconds)
        waiting.append(work)
    }

    /// Runs the oldest scheduled work that has not run yet, as if its delay had passed.
    func runNextWait() {
        guard !waiting.isEmpty else {
            Issue.record("no scheduled work is waiting to run")
            return
        }
        waiting.removeFirst()()
    }

    /// Runs every wait that is due, oldest first, until none is left. A coast tick schedules the next one, so this runs
    /// a whole coast. The limit stops a wait that never ends from looping forever.
    func runWaitsUntilNoneIsLeft(limit: Int = 10_000) {
        var ran = 0
        while !waiting.isEmpty {
            guard ran < limit else {
                Issue.record("the waits did not run out after \(limit) runs")
                return
            }
            runNextWait()
            ran += 1
        }
    }

    /// "move" for a pointer move, "scroll <phase> <pixels>" for a scroll phase, and "momentum <phase> <pixels>" for a
    /// coast phase. The pixels are the first axis only.
    private static func describe(_ event: CGEvent) -> String {
        guard event.type == .scrollWheel else { return "move" }
        let momentumPhases: [Int64: String] = [1: "begin", 2: "continue", 3: "end"]
        let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
        if momentum != 0 {
            let name = momentumPhases[momentum] ?? "other"
            return "momentum \(name) \(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))"
        }
        let phases: [Int64: String] = [1: "began", 2: "changed", 4: "ended"]
        let phase = phases[event.getIntegerValueField(.scrollWheelEventScrollPhase)] ?? "other"
        return "scroll \(phase) \(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))"
    }
}

/// A session wired to a fresh trace, with the window numbers `listed` on screen.
final class Rig {
    let trace: Trace
    let session: MiniScreenSwipeSession

    init(listed: Set<CGWindowID> = [42]) {
        let trace = Trace(listed: listed)
        self.trace = trace
        session = MiniScreenSwipeSession(sink: trace, windows: trace, scheduler: trace, clock: trace)
    }
}

/// A touch surface that puts every map point on `hit` and never finds a window above it.
struct StubSurface: MiniScreenTouchSurface {
    let hit: MiniScreenTarget

    func target(atMapPoint point: CGPoint) -> MiniScreenTarget? { hit }

    func isCovered(_ spot: CGPoint, above target: MiniScreenTarget) -> Bool { false }

    func scrollSpot(for spot: CGPoint, above target: MiniScreenTarget) -> CGPoint? { spot }
}

/// Starts a swipe at `spot`, then runs whatever `begin` scheduled, so the events it sent have gone out.
func startedRig(listed: Set<CGWindowID> = [42]) throws -> Rig {
    let rig = Rig(listed: listed)
    let started = try rig.session.begin(target: target, spot: spot)
    try #require(started)
    rig.trace.runWaitsUntilNoneIsLeft()
    return rig
}

/// The trace of a swipe that runs to its end, with the given changes in between.
func wholeSwipe(_ changes: String...) -> [String] {
    ["move", "scroll began 0"] + changes + ["scroll ended 0"]
}

func apply(_ commands: [MiniScreenCommand], to session: MiniScreenSwipeSession) throws {
    for command in commands {
        switch command {
        case .beginSwipe(let swipeTarget, let swipeSpot):
            try session.begin(target: swipeTarget, spot: swipeSpot)
        case .scroll(let delta):
            try session.scroll(by: delta)
        case .endSwipe:
            try session.end()
        case .cancelSwipe:
            try session.cancel()
        case .raise, .showMiniScreen, .hideMiniScreen, .resize:
            break
        }
    }
}
