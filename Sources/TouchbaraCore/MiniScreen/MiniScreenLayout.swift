import CoreGraphics

/// Where the mini screen panel, its grip and hide control, and the notch sit. Pure geometry in top-left-origin global
/// coordinates, the same space as the bar's row and the display's frame, so these rules need no window.
public enum MiniScreenLayout {
    /// The width of the strip beside the map. The strip holds the grip at its top and the hide control below it.
    public static let stripWidth: CGFloat = 24
    /// The grip is a square as wide as the strip, at the top of it.
    public static let gripSize: CGFloat = 24
    /// The notch as it is drawn, against the display's edge.
    public static let notchDrawnSize = CGSize(width: 6, height: 44)
    /// The notch's touch area. It is larger than the drawing so a finger can reach it, and it is transparent beyond
    /// the drawing.
    public static let notchHitSize = CGSize(width: 20, height: 64)

    /// The height of the map for `width`: the display's aspect ratio applied to the width, rounded to whole points.
    public static func mapHeight(width: CGFloat, display: CGRect) -> CGFloat {
        (width * display.height / display.width).rounded()
    }

    /// The panel's frame when it is shown. Its bottom edge is `gap` above the bar's top edge, and its outer edge
    /// is flush with the display's edge on `side`. The panel is the strip plus the map, so it is `stripWidth` wider
    /// than the map.
    public static func panelFrame(
        side: MiniScreenSide, display: CGRect, barRow: CGRect, gap: CGFloat, mapWidth: CGFloat
    ) -> CGRect {
        let height = mapHeight(width: mapWidth, display: display)
        let width = stripWidth + mapWidth
        let bottom = barRow.minY - gap
        let left = side == .right ? display.maxX - width : display.minX
        return CGRect(x: left, y: bottom - height, width: width, height: height)
    }

    /// The panel's frame when it is hidden: the same size, moved fully off the display's edge on `side`, so nothing of
    /// it is on screen.
    public static func hiddenFrame(side: MiniScreenSide, panel: CGRect, display: CGRect) -> CGRect {
        let left = side == .right ? display.maxX : display.minX - panel.width
        return CGRect(x: left, y: panel.minY, width: panel.width, height: panel.height)
    }

    /// The grip, the hide control and the map inside a shown panel. On the right side the strip is left of the map;
    /// on the left side it is right of the map.
    public static func regions(side: MiniScreenSide, panel: CGRect) -> MiniScreenPanelRegions {
        let stripX = side == .right ? panel.minX : panel.maxX - stripWidth
        let mapX = side == .right ? panel.minX + stripWidth : panel.minX
        let grip = CGRect(x: stripX, y: panel.minY, width: stripWidth, height: gripSize)
        let hide = CGRect(
            x: stripX, y: panel.minY + gripSize, width: stripWidth, height: panel.height - gripSize)
        let map = CGRect(x: mapX, y: panel.minY, width: panel.width - stripWidth, height: panel.height)
        return MiniScreenPanelRegions(grip: grip, hide: hide, map: map)
    }

    /// The notch on `side`: the drawn bar and its touch area. Both are flush with the display's edge. The drawn bar's
    /// bottom edge is `gap` above the bar's top edge, so its centre is `gap` plus half its height above that edge.
    public static func notch(
        side: MiniScreenSide, display: CGRect, barRow: CGRect, gap: CGFloat
    ) -> MiniScreenNotchFrames {
        let centreY = barRow.minY - gap - notchDrawnSize.height / 2
        return MiniScreenNotchFrames(
            drawn: edgeRect(size: notchDrawnSize, centreY: centreY, side: side, display: display),
            hit: edgeRect(size: notchHitSize, centreY: centreY, side: side, display: display))
    }

    /// A rectangle of `size`, flush with the display's edge on `side` and centred vertically on `centreY`.
    private static func edgeRect(
        size: CGSize, centreY: CGFloat, side: MiniScreenSide, display: CGRect
    ) -> CGRect {
        let left = side == .right ? display.maxX - size.width : display.minX
        return CGRect(x: left, y: centreY - size.height / 2, width: size.width, height: size.height)
    }
}

/// The three parts of a shown panel: the grip at the top of the strip, the hide control below it, and the map.
public struct MiniScreenPanelRegions: Equatable, Sendable {
    /// The grip, a square at the top of the strip.
    public let grip: CGRect
    /// The hide control: the rest of the strip, below the grip.
    public let hide: CGRect
    /// The map, beside the strip.
    public let map: CGRect

    public init(grip: CGRect, hide: CGRect, map: CGRect) {
        self.grip = grip
        self.hide = hide
        self.map = map
    }
}

/// The notch as it is drawn, and its touch area, both in top-left-origin global coordinates.
public struct MiniScreenNotchFrames: Equatable, Sendable {
    /// The notch as it is drawn.
    public let drawn: CGRect
    /// The area that takes a touch. It contains the drawn notch.
    public let hit: CGRect

    public init(drawn: CGRect, hit: CGRect) {
        self.drawn = drawn
        self.hit = hit
    }
}
