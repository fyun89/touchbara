import CoreGraphics
import Foundation

/// Decides when a window should be shortened so that it stops above the bar. Pure: the caller reads
/// windows and sets frames. A window is shortened when it overlaps the bar and is seen for the first
/// time, when its size has changed since it last settled, or when the bar's top edge has risen over it
/// since it last settled. A window that was only moved keeps its size and is left alone. A window that
/// still overlaps the bar after a shrink attempt is remembered and left alone. What is remembered about a
/// window is kept until its app quits (see `forget(processID:)`).
public struct WindowNudger: Equatable, Sendable {
    /// A bar top edge that moved this much or less is not a bar change, so rounding cannot shorten a window.
    private static let barTopTolerance: CGFloat = 0.5

    /// The size and bar a window settled at, and the process that owns the window.
    private struct Settled: Equatable, Sendable {
        let size: CGSize
        let bar: CGRect?
        let processID: pid_t
    }

    /// Windows that refused to shrink, by window id, with the process that owns each one.
    private var refusals: [Int: pid_t]
    /// The size and bar each seen window settled at, by window id, with the process that owns it.
    private var settled: [Int: Settled] = [:]

    /// Windows that refused to shrink. Kept in memory until their app quits or the caller is replaced.
    public var refusedIDs: Set<Int> {
        Set(refusals.keys)
    }

    /// The windows given here refuse to shrink. They belong to no app, so only `forget(processID:)` with
    /// `NudgeWindow.noProcessID` drops them.
    public init(refusedIDs: Set<Int> = []) {
        refusals = Dictionary(uniqueKeysWithValues: refusedIDs.map { ($0, NudgeWindow.noProcessID) })
    }

    /// The new frame for `window`, or nil when it should be left alone. `bar` is the bar's row in global
    /// coordinates; a window whose bottom edge is exactly on the Dock top (the bar's bottom) still counts.
    public func frameToApply(
        for window: NudgeWindow, bar: CGRect, mainScreen: CGRect, mouseButtonsDown: Bool
    ) -> CGRect? {
        guard !mouseButtonsDown, window.isStandard, !window.isFullScreen else { return nil }
        guard refusals[window.id] == nil else { return nil }
        let frame = window.frame
        guard mainScreen.intersects(frame), overlapsBarFromAbove(frame, bar: bar) else { return nil }
        guard isResized(window) || barRose(over: window, bar: bar) else { return nil }
        return CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: bar.minY - frame.minY)
    }

    /// Notes `window` as settled at `bar`, for a pass that did not shrink it. While a mouse button is down, a
    /// window is noted only when `canNoteDuringPress` allows it, so a window dragged under the bar from clear
    /// keeps its size, and a size changed during the press is still seen at the release. A full screen or
    /// non-standard window is not noted, so leaving full screen brings back the size from before. Without a
    /// bar, the window is noted with its size only, so a bar change is not seen for it, and nothing is noted
    /// during a press.
    public mutating func noteSettled(_ window: NudgeWindow, mouseButtonsDown: Bool, bar: CGRect? = nil) {
        guard window.isStandard, !window.isFullScreen else { return }
        guard !mouseButtonsDown || canNoteDuringPress(window, bar: bar) else { return }
        settled[window.id] = Settled(size: window.frame.size, bar: bar, processID: window.processID)
    }

    /// Records the result of a shrink attempt. The window's settled size is now its `actualFrame`, and its
    /// settled bar is `bar`. A window that still overlaps the bar after the attempt is remembered and left
    /// alone.
    public mutating func recordResult(for window: NudgeWindow, bar: CGRect, actualFrame: CGRect) {
        settled[window.id] = Settled(size: actualFrame.size, bar: bar, processID: window.processID)
        if overlapsBarFromAbove(actualFrame, bar: bar) {
            refusals[window.id] = window.processID
        }
    }

    /// Forgets the windows of `processID`, an app that has quit: their settled sizes, bars and refusals.
    /// A window of that app that is seen again counts as first seen. The windows of other apps are kept.
    public mutating func forget(processID: pid_t) {
        settled = settled.filter { $0.value.processID != processID }
        refusals = refusals.filter { $0.value != processID }
    }

    /// True when a window seen while a mouse button is down may be noted: it has no note yet, and it does not
    /// overlap the bar from above. Without a bar nothing counts as clear, so nothing is noted during a press.
    private func canNoteDuringPress(_ window: NudgeWindow, bar: CGRect?) -> Bool {
        guard settled[window.id] == nil, let bar else { return false }
        return !overlapsBarFromAbove(window.frame, bar: bar)
    }

    /// True when the window has no settled size yet (it is seen for the first time), or when its size differs
    /// from the size it settled at.
    private func isResized(_ window: NudgeWindow) -> Bool {
        guard let settledSize = settled[window.id]?.size else { return true }
        return settledSize != window.frame.size
    }

    /// True when the bar's top edge is more than `barTopTolerance` higher than when the window last settled.
    /// A window with no settled bar is never seen as risen over.
    private func barRose(over window: NudgeWindow, bar: CGRect) -> Bool {
        guard let settledBar = settled[window.id]?.bar else { return false }
        return settledBar.minY - bar.minY > Self.barTopTolerance
    }

    /// The window starts above the bar's top edge and reaches past it, horizontally overlapping the bar.
    private func overlapsBarFromAbove(_ frame: CGRect, bar: CGRect) -> Bool {
        frame.minY < bar.minY && frame.maxY > bar.minY && frame.minX < bar.maxX && frame.maxX > bar.minX
    }
}
