import CoreGraphics
import TouchbaraCore

/// Turns the touch rule's commands into system work: a raise through the raiser, and a swipe through the session, with
/// the on-screen dot following the finger. Each refusal and failure is reported as a reason that names no window. Main
/// thread only.
public final class MiniScreenGestureRouter {
    /// The display's frame in top-left global points, where the dot is shown. The coordinator sets it from the bar.
    public var displayFrame: CGRect = .zero

    private let raiser: any MiniScreenRaising
    private let session: any MiniScreenSwipeDriving
    private let dot: any MiniScreenDotDisplaying
    private let windows: MiniScreenWindowList
    private let isTrusted: () -> Bool
    private let dotLead: CGFloat
    private let report: (String) -> Void
    private var swipe: ActiveSwipe?

    /// The swipe under way: its target and its whole-point spot, where the events are posted, the finger's total travel
    /// so far, and the dot's path once the finger has moved in a direction.
    private struct ActiveSwipe {
        let target: MiniScreenTarget
        let spot: CGPoint
        var travelled = CGVector.zero
        var dotPath: MiniScreenDotTravel?
    }

    public init(
        raiser: any MiniScreenRaising, session: any MiniScreenSwipeDriving, dot: any MiniScreenDotDisplaying,
        windows: MiniScreenWindowList, isTrusted: @escaping () -> Bool, dotLead: CGFloat,
        report: @escaping (String) -> Void
    ) {
        self.raiser = raiser
        self.session = session
        self.dot = dot
        self.windows = windows
        self.isTrusted = isTrusted
        self.dotLead = dotLead
        self.report = report
    }

    /// Carries out one command. Show, hide and resize belong to the coordinator and are ignored here.
    public func route(_ command: MiniScreenCommand) {
        switch command {
        case .raise(let target): raise(target)
        case .beginSwipe(let target, let spot): beginSwipe(target: target, spot: spot)
        case .scroll(let delta): scroll(by: delta)
        case .endSwipe: endSwipe()
        case .cancelSwipe: cancelTouchSwipe()
        case .showMiniScreen, .hideMiniScreen, .resize: break
        }
    }

    /// Ends what the window list no longer holds. The session ends a swipe whose window has left and stops a coast
    /// whose window has left. The router finishes the dot of such a swipe. The coordinator calls this on each refresh.
    public func endIfTargetGone() {
        do {
            try session.endIfTargetGone()
        } catch {
            report("Ending a swipe whose window closed failed: \(error)")
        }
        guard let active = swipe, !isListed(active.target) else { return }
        swipe = nil
        dot.finish()
    }

    /// Stops the coast under way, if the session has one, and reports whether one was stopped. A failure is reported
    /// and counts as no stop, so the answer is false.
    @discardableResult
    public func stopCoast() -> Bool {
        do {
            return try session.stopCoast()
        } catch {
            report("Stopping the coast failed: \(error)")
            return false
        }
    }

    /// Cuts the swipe under way short at once, if there is one: the session cancels it, so it never coasts, and the dot
    /// is cancelled.
    public func cancelSwipe() {
        guard swipe != nil else { return }
        swipe = nil
        dot.cancel()
        do {
            try session.cancel()
        } catch {
            report("Ending the swipe failed: \(error)")
        }
    }

    private func raise(_ target: MiniScreenTarget) {
        guard isTrusted() else {
            report("Accessibility is off, so the window was not raised")
            return
        }
        guard let number = target.windowNumber, let bounds = windows.bounds(ofWindow: number) else {
            report("The window is not on screen, so it was not raised")
            return
        }
        let outcome = raiser.raise(windowNumber: number, bounds: bounds, ownerPID: target.ownerPID)
        if let reason = Self.refusal(for: outcome) {
            report(reason)
        }
    }

    /// The reason a raise was not made, or nil when the window was raised. The reason names no window.
    private static func refusal(for outcome: MiniScreenRaiseOutcome) -> String? {
        switch outcome {
        case .raised: return nil
        case .notTrusted: return "Accessibility is off, so the window was not raised"
        case .appPaused: return "The app did not answer in time, so its window was not raised"
        case .noMatchingWindow: return "No window of the app matched, so nothing was raised"
        case .failed(let step): return "Raising the window failed at step \(step)"
        }
    }

    private func beginSwipe(target: MiniScreenTarget, spot: CGPoint) {
        guard isTrusted() else {
            report("Accessibility is off, so the swipe did not start")
            return
        }
        do {
            let whole = try MiniScreenScrollPoster.wholePoints(spot)
            guard try session.begin(target: target, spot: whole) else { return }
            swipe = ActiveSwipe(target: target, spot: whole)
            dot.begin(displayFrame: displayFrame)
        } catch {
            report("The swipe did not start: \(error)")
        }
    }

    private func scroll(by delta: CGVector) {
        guard let active = swipe else { return }
        guard isTrusted() else {
            swipe = nil
            dot.cancel()
            cancelInSession()
            report("Accessibility is off, so the swipe stopped")
            return
        }
        guard isListed(active.target) else {
            endSwipe()
            return
        }
        do {
            try session.scroll(by: delta)
        } catch {
            swipe = nil
            dot.cancel()
            report("The swipe stopped: \(error)")
            return
        }
        follow(active, delta: delta)
    }

    /// Moves the dot to the finger's total travel. The dot's path is laid from the first movement that has a direction.
    private func follow(_ active: ActiveSwipe, delta: CGVector) {
        var updated = active
        updated.travelled.dx += delta.dx
        updated.travelled.dy += delta.dy
        if updated.dotPath == nil {
            updated.dotPath = MiniScreenDotTravel(spot: active.spot, fingerDelta: delta, lead: dotLead)
        }
        if let centre = updated.dotPath?.centre(travelled: updated.travelled) {
            dot.follow(at: centre)
        }
        swipe = updated
    }

    private func endSwipe() {
        closeSwipe { try session.end() }
    }

    /// The system cancelled the touch: the session cuts the swipe short, so it never coasts. The dot fades, as it
    /// does for a lift.
    private func cancelTouchSwipe() {
        closeSwipe { try session.cancel() }
    }

    /// Clears the swipe the router holds, has the session close it through `closeInSession`, and fades the dot.
    /// A failure cancels the dot and is reported.
    private func closeSwipe(_ closeInSession: () throws -> Void) {
        guard swipe != nil else { return }
        swipe = nil
        do {
            try closeInSession()
            dot.finish()
        } catch {
            dot.cancel()
            report("Ending the swipe failed: \(error)")
        }
    }

    /// Cancels the swipe in the session, for a swipe the router has already dropped, and reports a failure of
    /// that cancel.
    private func cancelInSession() {
        do {
            try session.cancel()
        } catch {
            report("Ending the swipe failed: \(error)")
        }
    }

    private func isListed(_ target: MiniScreenTarget) -> Bool {
        guard let number = target.windowNumber else { return false }
        return windows.isListed(number)
    }
}
