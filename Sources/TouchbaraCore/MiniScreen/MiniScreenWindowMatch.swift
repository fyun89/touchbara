import CoreGraphics

/// One Accessibility window of an app, as far as the choice of the window to raise needs it: the window
/// server's number for it and its frame. Both are optional, because the private lookup that gives a window
/// number can be missing or fail for a window, and Accessibility can leave a frame unread.
public struct AccessibilityWindowCandidate: Equatable, Sendable {
    /// The window server's number for the window, from the private lookup, or nil when the lookup is
    /// unavailable or failed for this window.
    public let windowNumber: CGWindowID?
    /// The window's frame, from AXPosition and AXSize, in top-left-origin global points, or nil when it could
    /// not be read.
    public let frame: CGRect?

    /// A candidate holding what the reads gave: the number where the private lookup found one, and the frame
    /// where Accessibility read one. Both default to nil, so a window the reads gave nothing for is a bare
    /// value that answers neither a number nor a frame.
    public init(windowNumber: CGWindowID? = nil, frame: CGRect? = nil) {
        self.windowNumber = windowNumber
        self.frame = frame
    }
}

/// The pure choice of which Accessibility window is the window a tap on the mini screen aims at. Pure: the caller
/// passes the window number and the bounds the window list gave for the target, and the app's Accessibility
/// windows in the order Accessibility lists them, and gets back the index of the window to raise or nil.
public enum MiniScreenWindowMatch {
    /// How far a frame edge may differ and still match, in points (1). The frame Accessibility reads for a
    /// window can sit a point off the frame the window list gave for that same window, so an exact
    /// comparison would miss the window it names.
    public static let frameTolerance: CGFloat = 1

    /// The index in `candidates` of the window to raise, or nil when none matches. A candidate carrying the
    /// target `windowNumber` answers first, because a number names a window exactly, and only a frame can
    /// place a window whose number could not be read. `candidates` is in the order Accessibility lists the
    /// windows, front to back, so a tie goes to the window nearer the front.
    public static func index(
        of windowNumber: CGWindowID, bounds: CGRect, in candidates: [AccessibilityWindowCandidate]
    ) -> Int? {
        if let named = candidates.firstIndex(where: { $0.windowNumber == windowNumber }) {
            return named
        }
        return candidates.firstIndex { Self.placed(at: bounds, matches: $0) }
    }

    /// True when `candidate` is placed by its frame alone: the system gave no window number for it, so only
    /// its frame can say which window it is, and that frame sits at `bounds` within `frameTolerance`. A
    /// candidate the system did name is never placed by a frame, because its number names another window.
    private static func placed(at bounds: CGRect, matches candidate: AccessibilityWindowCandidate) -> Bool {
        guard candidate.windowNumber == nil, let frame = candidate.frame else { return false }
        return sits(at: bounds, frame: frame)
    }

    /// True when the left, the top, the width and the height of `frame` each sit at the same value of
    /// `bounds`, to the tolerance. A frame within the tolerance is the window the tap named, while a frame
    /// further off is another window, and raising it would raise the wrong one.
    private static func sits(at bounds: CGRect, frame: CGRect) -> Bool {
        let left = withinTolerance(frame.minX, of: bounds.minX)
        let top = withinTolerance(frame.minY, of: bounds.minY)
        let wide = withinTolerance(frame.width, of: bounds.width)
        let tall = withinTolerance(frame.height, of: bounds.height)
        return left && top && wide && tall
    }

    /// True when `value` differs from `other` by at most `frameTolerance` points, on either side. A NaN or an
    /// infinite value leaves the difference outside the tolerance, so a frame holding one matches nothing.
    private static func withinTolerance(_ value: CGFloat, of other: CGFloat) -> Bool {
        abs(value - other) <= frameTolerance
    }
}
