import CoreGraphics
import Dispatch
import Foundation
import TouchbaraCore

/// Answers whether a window is in the window list the app holds most recently.
public protocol WindowListing {
    /// True while the window `windowNumber` is listed on screen in the list the app holds.
    func isListed(_ windowNumber: CGWindowID) -> Bool
}

/// Runs work once after a delay. The app uses the main queue. A test passes one that runs
/// the work when told to.
public protocol DelayScheduling {
    /// Runs `work` once, `seconds` from now.
    func runAfter(_ seconds: TimeInterval, _ work: @escaping () -> Void)
}

/// The app's scheduler: the main queue.
public struct MainQueueScheduling: DelayScheduling {
    public init() {}

    public func runAfter(_ seconds: TimeInterval, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}

/// Reads the time in seconds, to time a lift. Only differences between two readings matter, but the time must only
/// move forward.
public protocol MiniScreenClock {
    /// The current time in seconds.
    func now() -> TimeInterval
}

/// The app's clock: the seconds since the system started. It only moves forward.
public struct SystemUptimeClock: MiniScreenClock {
    public init() {}

    public func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}

/// The movement, per axis, that has not yet become a whole pixel. Each axis keeps its own part, so the total posted on
/// each axis follows the total movement on that axis.
struct WholePixelCarry {
    private var horizontal: CGFloat = 0
    private var vertical: CGFloat = 0

    /// Adds `movement` to what is owed on each axis, and returns the whole pixels of each axis, clamped to the range of
    /// the scroll event field. The part that is not whole stays owed.
    mutating func take(adding movement: CGVector) -> (horizontal: Int32, vertical: Int32) {
        let across = Self.takeWhole(&horizontal, adding: movement.dx)
        let down = Self.takeWhole(&vertical, adding: movement.dy)
        return (across, down)
    }

    private static func takeWhole(_ owed: inout CGFloat, adding movement: CGFloat) -> Int32 {
        owed += movement
        let whole = owed.rounded(.towardZero)
        let clamped = min(max(whole, CGFloat(Int32.min)), CGFloat(Int32.max))
        owed -= clamped
        return Int32(clamped)
    }
}

/// One swipe under way. Its began phase has gone out, so its scroll is open until its end phase goes out.
private struct Swipe {
    let target: MiniScreenTarget
    let spot: CGPoint
    var carry = WholePixelCarry()
    /// The finger's movement so far, in points: the sum of its movements, in the touch rule's direction.
    var position = CGPoint.zero
    /// The recent positions with the times they arrived. Only the last `MiniScreenFlick.measuredSeconds` are kept,
    /// which is all that a lift's speed reads.
    var trail: [MiniScreenFlickSample] = []

    /// Adds `movement` to the finger's position, and records the position at `time`.
    mutating func record(_ movement: CGVector, at time: TimeInterval) {
        position.x += movement.dx
        position.y += movement.dy
        trail.append(MiniScreenFlickSample(position: position, time: time))
        trail.removeAll { time - $0.time > MiniScreenFlick.measuredSeconds }
    }
}

/// A coast under way after a flick: the momentum phases that carry on a scroll, a frame at a time, until its motion
/// stops or it is stopped.
private struct Coast {
    let number: Int
    let target: MiniScreenTarget
    let spot: CGPoint
    var motion: MiniScreenCoast
    var carry = WholePixelCarry()

    /// The whole pixels of the next frame, or nil once the motion has stopped. The motion is the finger's, so it goes
    /// through `scrollMovement`, as a swipe's changes do.
    mutating func nextPixels() -> (horizontal: Int32, vertical: Int32)? {
        guard let movement = motion.nextMovement() else { return nil }
        return carry.take(adding: scrollMovement(forFingerMovement: movement))
    }
}

/// The scroll movement, in points, for a finger movement. Natural scrolling: the finger's movement passes through
/// unchanged on both axes, so the content is meant to follow the finger. A swipe's changes and a coast's frames both
/// take their sign here, so the two cannot disagree. Only a live swipe shows whether the direction feels right.
private func scrollMovement(forFingerMovement movement: CGVector) -> CGVector {
    movement
}

/// One mini screen swipe at a time, and the coast that follows a flick. It scrolls its target by posting a pointer move to
/// a spot and the scroll phases there, on both axes. The pointer move and the began phase go out at once when a swipe
/// begins, so the window behind the panel gets them without a wait.
///
/// A new swipe may begin while a coast is still under way. It ends that coast at once, with the coast's momentum end,
/// and then posts its own pointer move and began phase.
///
/// A lift that is fast enough coasts. Its momentum phases carry on from the scroll, each frame a little less far, until
/// the motion is below the stop speed. A new swipe, a stop, a window that leaves the list, a release or a use of the
/// mouse ends the coast at once.
///
/// Spots and movements use the top-left global space of scroll and pointer events, the same space as the window list.
/// Main thread only.
public final class MiniScreenSwipeSession {
    /// The distance, in points, that the pointer must move from a coast's spot before the mouse counts as in use. A
    /// coast stops at this distance or more, and continues while the pointer is nearer.
    private static let mouseMoveLimit: CGFloat = 1

    private let sink: any EventSink
    private let windows: any WindowListing
    private let scheduler: any DelayScheduling
    private let clock: any MiniScreenClock
    /// The pointer that each coast frame reads, to see whether the mouse is in use. Nil means no pointer is read.
    private let pointer: (any PointerReading)?
    /// The swipe under way, or nil when none is.
    private var current: Swipe?
    /// The coast under way, or nil when none is.
    private var coast: Coast?
    /// The number the next coast takes. Each frame carries the number of the coast it was made for, so a frame that is
    /// left over from a stopped or replaced coast does nothing.
    private var nextNumber = 0

    /// A session that posts to `sink`, asks `windows` whether a target is still listed, runs its coast frames on
    /// `scheduler`, and reads the time from `clock`. With a `pointer`, each coast frame reads it, and a coast stops
    /// once the mouse is in use. Without one, no pointer is read.
    public init(
        sink: any EventSink, windows: any WindowListing,
        scheduler: any DelayScheduling, clock: any MiniScreenClock = SystemUptimeClock(),
        pointer: (any PointerReading)? = nil
    ) {
        self.sink = sink
        self.windows = windows
        self.scheduler = scheduler
        self.clock = clock
        self.pointer = pointer
    }

    /// A session released mid-swipe or mid-coast leaves nothing open at the window server. A coast's momentum end
    /// goes out, or, for a swipe whose began phase has gone out, its scroll end.
    deinit {
        if let stopped = coast {
            if let end = try? MiniScreenScrollPoster.momentumEvent(
                .ended, deltaX: 0, deltaY: 0, at: stopped.spot)
            {
                sink.post(end)
            }
        } else if let swipe = current,
            let ended = try? MiniScreenScrollPoster.scrollEvent(.ended, pixels: 0, at: swipe.spot)
        {
            sink.post(ended)
        }
    }

    /// True from `begin` until the swipe is over and any coast has stopped.
    public var isActive: Bool {
        current != nil || coast != nil
    }

    /// Starts a swipe that scrolls `target` with its scroll at `spot`. The pointer move and the began phase go out at
    /// once. A coast still under way ends first, with its momentum end, and that end goes out before the new swipe's
    /// events.
    ///
    /// Returns false, and changes nothing, when a swipe is already under way, when the target has no window number, or
    /// when its window is not listed.
    /// - Throws: `SystemError.refused` for a spot that is not finite, or the error from building one of the events.
    ///   Nothing has changed then.
    @discardableResult
    public func begin(target: MiniScreenTarget, spot: CGPoint) throws -> Bool {
        guard current == nil else { return false }
        let whole = try MiniScreenScrollPoster.wholePoints(spot)
        guard isListed(target) else { return false }
        let move = try MiniScreenScrollPoster.pointerMoveEvent(at: whole)
        let began = try MiniScreenScrollPoster.scrollEvent(.began, pixels: 0, at: whole)
        let coastEnd = try coast.map {
            try MiniScreenScrollPoster.momentumEvent(.ended, deltaX: 0, deltaY: 0, at: $0.spot)
        }
        coast = nil
        if let coastEnd {
            sink.post(coastEnd)
        }
        current = Swipe(target: target, spot: whole)
        sink.post(move)
        sink.post(began)
        return true
    }

    /// Scrolls the swipe by `delta`. Its movement on both axes, in points, becomes one change at the spot in whole
    /// pixels, and the part on each axis that is not whole is carried into that axis's next change. The movement
    /// passes through on both axes, as `scrollMovement` gives it. The movement is also recorded, with its time, for
    /// the speed of a lift.
    ///
    /// A movement that is not finite ends the swipe. A target that has left the window list ends it too, and this
    /// movement is not posted. Nothing happens when no swipe is under way, or after its end.
    /// - Throws: `SystemError.refused` for a movement that is not finite, or the error from building the change. The
    ///   swipe is ended before the error.
    public func scroll(by delta: CGVector) throws {
        guard let swipe = current else { return }
        guard delta.dx.isFinite, delta.dy.isFinite else {
            abandon()
            throw SystemError.refused("The swipe's movement is not a number, so nothing is sent")
        }
        guard isListed(swipe.target) else {
            try end()
            return
        }
        current?.record(delta, at: clock.now())
        guard
            let pixels = current?.carry.take(adding: scrollMovement(forFingerMovement: delta)),
            pixels.horizontal != 0 || pixels.vertical != 0
        else { return }
        do {
            sink.post(
                try MiniScreenScrollPoster.scrollEvent(
                    .changed, deltaX: pixels.horizontal, deltaY: pixels.vertical, at: swipe.spot))
        } catch {
            abandon()
            throw error
        }
    }

    /// Ends the swipe. Its end phase goes out at the spot. A lift whose speed is at least the flick speed, while its
    /// window is still listed, starts a coast, and the coast's first momentum phase goes out right after the end.
    /// Nothing happens when no swipe is under way. A touch the system cancels calls `cancel()` instead, which ends the
    /// swipe the same way but never coasts.
    /// - Throws: the error from building an end phase or the first coast phase. The swipe is ended before the error.
    public func end() throws {
        try endSwipe(coasting: true)
    }

    /// Cuts the swipe short, for a touch the system cancelled. It ends as `end()` does, with its end phase at the spot,
    /// but it never starts a coast, however fast the finger moved, because a swipe cut short is not a lift. Nothing
    /// happens when no swipe is under way.
    /// - Throws: the error from building an end phase. The swipe is ended before the error.
    public func cancel() throws {
        try endSwipe(coasting: false)
    }

    /// Ends what the window list no longer holds. A swipe whose window has left the list ends, as `end()` does, and a
    /// coast whose window has left stops, as `stopCoast()` does. The app calls this on each refresh of its window list,
    /// so a window that closes while the finger rests still ends its swipe. Nothing happens while the window is listed.
    /// - Throws: the error from `end()` or `stopCoast()`.
    public func endIfTargetGone() throws {
        if let swipe = current, !isListed(swipe.target) {
            try end()
        }
        if let stopped = coast, !isListed(stopped.target) {
            try stopCoast()
        }
    }

    /// Stops the coast under way, if one is: its momentum end goes out at the spot. Returns true when a coast was
    /// stopped, and false when none was under way. The app calls this when the finger touches the map or the panel,
    /// and when the bar hides, the mini screen is turned off, or the touches are cancelled.
    /// - Throws: the error from building the momentum end. The coast is stopped before it.
    @discardableResult
    public func stopCoast() throws -> Bool {
        guard let stopped = coast else { return false }
        coast = nil
        sink.post(try MiniScreenScrollPoster.momentumEvent(.ended, deltaX: 0, deltaY: 0, at: stopped.spot))
        return true
    }

    /// Ends what is open at a lock or a sleep, and posts nothing more. An open scroll gets its one ended phase, and a
    /// coast under way gets its one momentum end. Nothing else goes out: a flick starts no coast. Afterwards the
    /// session is idle, so the ordinary end and stop calls post nothing, and a later swipe begins as usual.
    /// - Throws: the error from building an end phase. The session is idle before the error.
    public func stopSilently() throws {
        let swipe = current
        let stopped = coast
        current = nil
        coast = nil
        if let swipe {
            sink.post(try MiniScreenScrollPoster.scrollEvent(.ended, pixels: 0, at: swipe.spot))
        }
        if let stopped {
            sink.post(
                try MiniScreenScrollPoster.momentumEvent(.ended, deltaX: 0, deltaY: 0, at: stopped.spot))
        }
    }

    /// Whether the window of `target` is listed now. A target without a window number is never listed.
    private func isListed(_ target: MiniScreenTarget) -> Bool {
        guard let windowNumber = target.windowNumber else { return false }
        return windows.isListed(windowNumber)
    }

    /// Whether the mouse is in use, so a coast must stop. It is in use while a mouse button is held down, or while the
    /// pointer is `mouseMoveLimit` points or more from `spot`. A location that is not a number, from a pointer that
    /// cannot be read, counts as moved. Without a pointer reader the mouse is never in use.
    private func mouseIsInUse(from spot: CGPoint) -> Bool {
        guard let pointer else { return false }
        if pointer.isButtonDown { return true }
        let location = pointer.location
        let distance = hypot(location.x - spot.x, location.y - spot.y)
        return distance.isNaN || distance >= Self.mouseMoveLimit
    }

    /// Ends the swipe, with its end phase at the spot. Only an end that may coast reads the flick speed, so a cancel
    /// never asks the clock for it.
    private func endSwipe(coasting: Bool) throws {
        guard let swipe = current else { return }
        let ended: CGEvent
        do {
            ended = try MiniScreenScrollPoster.scrollEvent(.ended, pixels: 0, at: swipe.spot)
        } catch {
            abandon()
            throw error
        }
        let velocity = coasting ? flickVelocity(for: swipe) : nil
        current = nil
        sink.post(ended)
        if let velocity {
            try startCoast(velocity, target: swipe.target, spot: swipe.spot)
        }
    }

    /// The velocity that a lift coasts at, when the swipe is a flick and its window is still listed. Nil otherwise.
    private func flickVelocity(for swipe: Swipe) -> CGVector? {
        guard isListed(swipe.target) else { return nil }
        let velocity = MiniScreenFlick.velocity(of: swipe.trail, endingAt: clock.now())
        return MiniScreenFlick.startsCoast(velocity) ? velocity : nil
    }

    /// Starts a coast at `velocity`. Its first momentum phase goes out now, with the first frame's movement, and its
    /// next frame is scheduled. If that first phase cannot be built, the error is thrown and no coast runs.
    private func startCoast(_ velocity: CGVector, target: MiniScreenTarget, spot: CGPoint) throws {
        let number = nextNumber
        nextNumber += 1
        var started = Coast(
            number: number, target: target, spot: spot, motion: MiniScreenCoast(velocity: velocity))
        guard let pixels = started.nextPixels() else { return }
        sink.post(
            try MiniScreenScrollPoster.momentumEvent(
                .begin, deltaX: pixels.horizontal, deltaY: pixels.vertical, at: spot))
        coast = started
        scheduleFrame(number)
    }

    /// Schedules the next frame of the coast `number`.
    private func scheduleFrame(_ number: Int) {
        scheduler.runAfter(MiniScreenCoast.tickSeconds) { [weak self] in
            self?.frame(number: number)
        }
    }

    /// One frame of the coast `number`. A frame of a coast that has been stopped or replaced does nothing. Otherwise
    /// the coast stops, with its momentum end, when the mouse is in use, when its window has left the list, or when its
    /// motion has stopped. Any other frame posts its movement and schedules the next.
    private func frame(number: Int) {
        guard var running = coast, running.number == number else { return }
        if mouseIsInUse(from: running.spot) {
            _ = try? stopCoast()
            return
        }
        guard isListed(running.target) else {
            _ = try? stopCoast()
            return
        }
        guard let pixels = running.nextPixels() else {
            _ = try? stopCoast()
            return
        }
        coast = running
        do {
            sink.post(
                try MiniScreenScrollPoster.momentumEvent(
                    .continued, deltaX: pixels.horizontal, deltaY: pixels.vertical, at: running.spot))
        } catch {
            // No frame can be built, so no momentum end can be built either. The coast is dropped. No caller waits
            // for this error, so it is not thrown.
            coast = nil
            return
        }
        scheduleFrame(number)
    }

    /// Ends the swipe after an error. Its end phase goes out if it can be built, so the swipe does not stay open at
    /// the window server. A failure to build that end phase is not reported on top of the error being thrown. It is
    /// dropped here.
    private func abandon() {
        guard let swipe = current else { return }
        if let ended = try? MiniScreenScrollPoster.scrollEvent(.ended, pixels: 0, at: swipe.spot) {
            sink.post(ended)
        }
        current = nil
    }
}
