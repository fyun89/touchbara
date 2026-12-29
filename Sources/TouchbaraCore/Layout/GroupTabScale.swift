import CoreGraphics

/// The group tab strip at the bar's scale: its height and frame on the screen, and the frames of its tabs.
/// `GroupTabs` lays the tabs out in design points. This takes those design points to the screen at the bar's scale,
/// so the app reads the frames and does no arithmetic of its own.
public enum GroupTabScale {
    /// One tab's frame inside the strip, in the strip's design points, with the strip's left edge at 0.
    public struct TabFrame: Equatable, Sendable {
        /// The tab's frame in the strip's design points: its x from the strip's left edge, and the design height.
        public let frame: CGRect
        /// True when the tab shows its group name beside its icon, and false when it shows the icon alone.
        public let showsName: Bool
    }

    /// The strip on the screen, the size its host lays out at, and its tabs.
    public struct Strip: Equatable, Sendable {
        /// The strip's rectangle on the screen, in top-left global coordinates.
        public let frame: CGRect
        /// The size the strip lays out at, in design points: its width and its height, both over the factor.
        public let hostDesignSize: CGSize
        /// One frame for each tab, in the order of the groups.
        public let tabs: [TabFrame]
    }

    /// The strip's height on the screen at `scale`: its design height, rounded to whole points as a bar height is.
    public static func stripHeight(scale: BarScale) -> CGFloat {
        scale.realHeight(natural: GroupTabs.height)
    }

    /// The strip for the groups `ids`, whose titles measure `nameWidths`, on the top edge of `row`, the bar's row in
    /// top-left global coordinates. When `belowBar` is true the strip hangs from the row's bottom edge instead,
    /// because the popup sits below the bar.
    public static func strip(
        ids: [GroupID], nameWidths: [CGFloat], row: CGRect, belowBar: Bool, scale: BarScale
    ) -> Strip {
        let frames = GroupTabs.layout(
            ids: ids, nameWidths: nameWidths, barWidth: scale.virtualWidth(real: row.width))
        let left = frames.first?.x ?? 0
        let right = frames.last.map { $0.x + $0.width } ?? left
        let designHeight = scale.virtualHeight(natural: GroupTabs.height)
        let screenHeight = stripHeight(scale: scale)
        let screenY = belowBar ? row.maxY : row.minY - screenHeight
        let screenFrame = CGRect(
            x: row.minX + scale.realLength(design: left), y: screenY,
            width: scale.realLength(design: right - left), height: screenHeight)
        let tabs = frames.map { tab in
            TabFrame(
                frame: CGRect(x: tab.x - left, y: 0, width: tab.width, height: designHeight),
                showsName: tab.showsName)
        }
        let hostSize = CGSize(width: right - left, height: designHeight)
        return Strip(frame: screenFrame, hostDesignSize: hostSize, tabs: tabs)
    }
}
