import CoreGraphics

/// The mini screen's touch surface: the outlines the map draws, and the windows of the window list in stacking order,
/// front to back, each with its opacity, click-through flag and full-display overlay flag. A touch finds its target
/// among the outlines, and a swipe is covered when a window above its target holds the spot.
public struct MiniScreenSurface: MiniScreenTouchSurface, Equatable, Sendable {
    public let outlines: [MiniScreenOutline]
    public let windows: [StackedWindow]
    /// The mini screen panel's frame, in top-left global points, or nil when the surface has none. A swipe's spot is kept
    /// clear of it (see `MiniScreenScrollSpot`).
    public let panelFrame: CGRect?
    /// The frames of the active displays, in top-left global points. A moved spot must lie on one of them.
    public let displayFrames: [CGRect]

    public init(
        outlines: [MiniScreenOutline], windows: [StackedWindow], panelFrame: CGRect? = nil,
        displayFrames: [CGRect] = []
    ) {
        self.outlines = outlines
        self.windows = windows
        self.panelFrame = panelFrame
        self.displayFrames = displayFrames
    }

    /// The surface from one window-list read. The stacking list keeps the order of `reads`, which is front to back,
    /// and a window is click-through when its number is in `clickThroughNumbers`. A window is a full-display overlay
    /// when it lies at the Dock's window level or above and holds one of `displayFrames`. With no display frames,
    /// none is. `panelFrame` is the mini screen panel's frame, which a swipe's spot is kept clear of.
    public static func make(
        outlines: [MiniScreenOutline], reads: [MiniScreenWindowRead], clickThroughNumbers: Set<CGWindowID>,
        displayFrames: [CGRect] = [], panelFrame: CGRect? = nil
    ) -> MiniScreenSurface {
        let windows = reads.map { read in
            StackedWindow(
                windowNumber: read.window.windowNumber, bounds: read.window.bounds, alpha: read.alpha,
                isClickThrough: read.window.windowNumber.map { clickThroughNumbers.contains($0) } ?? false,
                isFullDisplayOverlay: MiniScreenStacking.isFullDisplayOverlay(
                    layer: read.window.layer, bounds: read.window.bounds, displayFrames: displayFrames))
        }
        return MiniScreenSurface(
            outlines: outlines, windows: windows, panelFrame: panelFrame, displayFrames: displayFrames)
    }

    /// The target under a map point: the front-most outline holding it, or nil on empty ground.
    public func target(atMapPoint point: CGPoint) -> MiniScreenTarget? {
        guard let outline = MiniScreenStacking.outline(at: point, in: outlines) else { return nil }
        return MiniScreenTarget(windowNumber: outline.windowNumber, ownerPID: outline.ownerPID)
    }

    /// Whether a window above `target` covers the screen point `spot`.
    public func isCovered(_ spot: CGPoint, above target: MiniScreenTarget) -> Bool {
        MiniScreenStacking.isCovered(target: target.windowNumber, at: spot, in: windows)
    }

    /// The spot a swipe on `target` scrolls at, for a touch whose spot is `spot` (see `MiniScreenScrollSpot.choose`). The
    /// bounds of the target come from the window list. Nil when the target is not listed, or when no spot is free.
    public func scrollSpot(for spot: CGPoint, above target: MiniScreenTarget) -> CGPoint? {
        guard
            let number = target.windowNumber,
            let bounds = windows.first(where: { $0.windowNumber == number })?.bounds
        else { return nil }
        return MiniScreenScrollSpot.choose(
            spot: spot, target: bounds, panel: panelFrame, displays: displayFrames
        ) { point in
            isCovered(point, above: target)
        }
    }
}
