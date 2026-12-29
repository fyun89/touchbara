import AppKit
import TouchbaraCore
import TouchbaraSystem

/// Colours, sizes and fonts of the dark Touch Bar look. Change the look here and nowhere else.
enum BarTheme {
    /// The black of the mirror and the status strip: the classic colour of Core's default appearance. The bar's own
    /// ground takes the applied look, and so does the ink of the edit grid's slats, both from `GroundColour`.
    static let background = color(Appearance.defaults.classicColor)
    /// The alpha of the flat tinted fill, the fallback of real Liquid Glass.
    static let flatGlassAlpha: CGFloat = 0.6
    /// The corner radius of the bar's glass, square like the rest of the bar.
    static let glassCornerRadius: CGFloat = 0
    static let buttonFill = color(Swatches.buttonFill)
    static let toggleOnFill = NSColor(calibratedRed: 0.18, green: 0.44, blue: 0.95, alpha: 1)
    static let foreground = NSColor.white
    static let disabledForeground = NSColor(white: 0.5, alpha: 1)

    static let buttonCornerRadius: CGFloat = 7
    static let itemInset: CGFloat = 4
    static let itemSpacing: CGFloat = 8
    static let symbolPointSize: CGFloat = 14
    /// The side of an app's own icon on the switch of an app view. The icon is drawn in its own colours, not as a
    /// template, so the bar's tint never covers it.
    static let appIconPointSize: CGFloat = 14
    /// The side of the app badge on an app command button: the app's own icon, drawn at the top right corner.
    static let appBadgeSize: CGFloat = 10
    /// How far the app badge sits in from the right and top edges of its button.
    static let appBadgeInset: CGFloat = 3
    static let symbolGap: CGFloat = 4
    /// The room a bar button keeps on both sides of its icon and its name, so that the two sides are equal
    /// and a long name is cut with that room left.
    static let buttonContentMargin: CGFloat = 6
    static let disabledAlpha: CGFloat = 0.45
    /// Room around a symbol, added to the symbol size to get the icon's frame.
    static let symbolFrameInset: CGFloat = 4
    /// The width of the button at the right end of the status message.
    static let statusButtonWidth: CGFloat = 160
    /// The width of the mirror bar's button that returns to the function keys.
    static let mirrorSwitchWidth: CGFloat = 110
    /// The alpha of the group switch while its group is edited, so that it looks inert.
    static let inertSwitchAlpha: CGFloat = 0.4

    /// The thin line under the pin's symbol that shows how long is left of the return time.
    static let countdownHeight: CGFloat = 2
    /// The colour of that line: white, the bar's `foreground`.
    static let countdownColour = foreground
    /// How far in from the left and from the right of the pin the line starts, so it is shorter than the pin.
    static let countdownInset: CGFloat = 6
    /// How far above the bottom edge of the pin the line sits.
    static let countdownBottomInset: CGFloat = 3

    static let titleFont = NSFont.systemFont(ofSize: 13, weight: .medium)

    /// Edit mode: the X on each bar item, the outline of a spacer, and the marker where a dropped item will go.
    /// A bar item's X is 14 pt, 3 pt in from the corner, and a press 3 pt outside it still removes the item, except
    /// where the resize grip lies (see `EditMarkGeometry.removes`). A spacer's X is smaller and has no slop, so the
    /// rest of a spacer still drags.
    static let editMarkStyle = EditMarkStyle(size: 14, inset: 3, hitSlop: 3)
    static let editSpacerMarkStyle = EditMarkStyle(size: 8, inset: 2, hitSlop: 0)
    static let editMarkLineWidth: CGFloat = 1.4
    /// How far the cross of the X is drawn inside the round mark.
    static let editMarkCrossInset: CGFloat = 3.5
    static let editMarkFill = NSColor(white: 0.1, alpha: 0.9)
    static let editMarkStroke = NSColor.white
    /// The resize grip on the right edge of a bar item: a strip drawn in `editMarkStroke` at 60 percent, low
    /// on the edge so it stays clear of the X at the usual bar heights; at the shortest bars the top of the
    /// grip can lie under the X, where the X removes the item.
    static let editGripAlpha: CGFloat = 0.6
    static let editGripFill = editMarkStroke.withAlphaComponent(editGripAlpha)
    /// Half the grip's width, so that both of its ends are round.
    static let editGripRadius: CGFloat = 1
    /// The dashed outline of a spacer.
    static let editOutline = NSColor(white: 0.7, alpha: 1)
    static let editOutlineInset: CGFloat = 1
    static let editOutlineRadius: CGFloat = 5
    static let editOutlineLineWidth: CGFloat = 1
    static let editOutlineDash: [CGFloat] = [3, 2]
    /// A press must move this far, in drawn-bar points (the points the layout works in), before it starts a drag or
    /// a resize. On a bar drawn at a scale of 0.85 the threshold is 3.4 screen points.
    static let editDragThreshold: CGFloat = 4
    static let insertionMarker = NSColor(calibratedRed: 0.18, green: 0.44, blue: 0.95, alpha: 1)
    static let insertionMarkerWidth: CGFloat = 2
    /// The outline of the bar button a tile would swap with: the insertion blue, drawn `insertionMarkerWidth` wide at
    /// the button's corner radius.
    static let swapTargetStroke = insertionMarker
    /// How long an item takes to slide to its new place while another item is dragged.
    static let moveDuration: TimeInterval = 0.15

    /// Edit mode: grid slats, the faint vertical lines at the start of every grid unit of the bar. The bar's layer
    /// draws them under the items while a group is edited, and nowhere else. They are a guide for the eye, not a snap
    /// grid, and the blue insertion marker stays the strongest line in the bar.
    static let editGridLine = NSColor.white
    /// The peak opacity of a white slat, where its fade is at its strongest.
    static let editGridLineAlpha: CGFloat = 0.10
    /// The peak opacity of a black slat on a light ground, where a faint white line could not be seen.
    static let editGridLineLightAlpha: CGFloat = 0.14
    /// The width of a slat in points, a hairline so that the insertion marker is still the strongest line.
    static let editGridLineWidth: CGFloat = 1
    /// How far each end of a slat fades, as a share of the bar's height, so a slat is strongest through the middle.
    static let editGridFadeStop: CGFloat = 0.3

    /// The peak colour of a slat on `ground`, which `GridSlats.ink(onGround:)` picks: white at
    /// `editGridLineAlpha` on a dark ground and black at `editGridLineLightAlpha` on a light one. The slats keep
    /// this alpha of their own, so it never multiplies with the opacity of the bar.
    static func editGridPeakColour(onGround ground: HexColor) -> NSColor {
        switch GridSlats.ink(onGround: ground) {
        case .white:
            return editGridLine.withAlphaComponent(editGridLineAlpha)
        case .black:
            return NSColor.black.withAlphaComponent(editGridLineLightAlpha)
        }
    }

    /// Edit mode: the inventory popup above the bar. Its rows are a header, a message line, and the tiles.
    static let popupBackground = NSColor(white: 0.12, alpha: 1)
    static let popupText = NSColor(white: 0.85, alpha: 1)
    static let popupMessageFont = NSFont.systemFont(ofSize: 11)
    static let popupGap: CGFloat = 6
    static let popupPadding: CGFloat = 8
    static let popupHeaderHeight: CGFloat = 24
    static let popupLineHeight: CGFloat = 18
    static let popupRowSpacing: CGFloat = 4
    /// The popup's height beyond the bar's height: the padding, the header, the message line and the spacing.
    static var popupChromeHeight: CGFloat {
        2 * popupPadding + popupHeaderHeight + popupLineHeight + 2 * popupRowSpacing
    }

    /// The tooltip: one line of text above the button under the pointer. The
    /// bar's app is not active while the bar is used, and AppKit does not
    /// show its own tooltip for an inactive app, so the bar shows its own.
    static let tooltipBackground = NSColor(white: 0.12, alpha: 0.95)
    static let tooltipText = NSColor.white
    static let tooltipFont = NSFont.systemFont(ofSize: 11)
    static let tooltipCornerRadius: CGFloat = 5
    static let tooltipPadding: CGFloat = 6
    /// How long the pointer must rest on a button before its tooltip shows.
    static let tooltipDelay: TimeInterval = 0.5
    /// The space between a button and its tooltip.
    static let tooltipGap: CGFloat = 4

    /// An sRGB colour from the three channels of a Core colour, at `alpha`. The channels are counted 0 to 255,
    /// like the config file writes them. The ground of the bar is built from this, so an appearance colour keeps
    /// the colour and takes its own alpha.
    static func color(_ colour: HexColor, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat(colour.red) / 255, green: CGFloat(colour.green) / 255,
            blue: CGFloat(colour.blue) / 255, alpha: alpha)
    }
}
