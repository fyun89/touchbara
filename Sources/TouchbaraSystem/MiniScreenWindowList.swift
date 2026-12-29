import CoreGraphics
import TouchbaraCore

/// The window list the mini screen last read: which window numbers are on screen, and where. A swipe asks it whether its
/// target is still listed, and a raise asks it for the target's bounds. The app refreshes it with each read on the main
/// thread, and nothing else writes it.
public final class MiniScreenWindowList: WindowListing {
    private var boundsByNumber: [CGWindowID: CGRect] = [:]

    public init() {}

    /// Replaces the list with the windows of `reads`. A window with no number is not kept, since no swipe or raise can
    /// name it. When two windows share a number, the one earlier in `reads` (the front-most) is kept.
    public func update(_ reads: [MiniScreenWindowRead]) {
        var bounds: [CGWindowID: CGRect] = [:]
        for read in reads {
            guard let number = read.window.windowNumber, bounds[number] == nil else { continue }
            bounds[number] = read.window.bounds
        }
        boundsByNumber = bounds
    }

    public func isListed(_ windowNumber: CGWindowID) -> Bool {
        boundsByNumber[windowNumber] != nil
    }

    /// The bounds of the window `windowNumber` in the last read, or nil when it is not listed.
    public func bounds(ofWindow windowNumber: CGWindowID) -> CGRect? {
        boundsByNumber[windowNumber]
    }
}
