import AppKit
import TouchbaraCore

/// The look of the mini screen, in one place: the sizes and timings of the panel, the icons, the outlines, the grip
/// and the notch, the dot and its touch trail, and the colours, fonts and words of the map. Colours and fonts
/// build on `BarTheme`, which keeps its own look. Change them here and nowhere else.
enum MiniScreenTheme {
    /// How long the panel takes to slide in or out toward its screen edge.
    static let slideDuration: TimeInterval = 0.2
    /// The diameter of the on-screen dot that follows a swipe.
    static let dotDiameter: CGFloat = 10
    /// The opacity of the dot and of its trail, on the screen and in the map: white, very transparent.
    static let dotAlpha: CGFloat = 0.25
    /// The ink of the on-screen dot, of its trail and of the map's touch trail: the white of the bar at the
    /// dot's opacity, so every trail is drawn in one colour.
    static let trailInk: NSColor = BarTheme.foreground.withAlphaComponent(dotAlpha)
    /// How far the dot's travel reaches from the swipe's spot on each side, in points:
    /// it starts this far behind the spot and ends this far ahead of it.
    static let dotLead: CGFloat = 24
    /// How far the on-screen dot travels before it has faded out, in points: its whole travel, from a lead
    /// behind the spot to a lead ahead of it. The dot and its trail fade as the dot goes.
    static let dotFadeTravel: CGFloat = 2 * dotLead
    /// How many points the on-screen dot's trail keeps: the newest ones, so a long swipe draws a short line
    /// behind the dot. The map's touch trail keeps the whole gesture.
    static let dotTrailPoints = 64
    /// The width in points of the line that trails behind the dot, on the screen and in the map.
    static let trailWidth: CGFloat = 3
    /// How long the dot and its trail take to fade out after the finger lifts, on the screen and in the map.
    static let trailFadeSeconds: TimeInterval = 0.3
    /// The diameter of the dot under the finger in the map's touch trail, drawn inside the map only.
    static let touchDotDiameter: CGFloat = 12

    /// The side of an app icon drawn in an outline on the mini screen.
    static let miniScreenIconSize: CGFloat = 16
    /// The ground of the side strip: the popup's background at the map's default opacity. The strip keeps
    /// this one ground whatever the two opacity settings hold, since it is not the map, and a faded map need
    /// not fade the strip beside it.
    static let stripGround = BarTheme.popupBackground.withAlphaComponent(
        CGFloat(MiniScreenOpacity.defaultMap))
    /// The ground of the map at `opacity`, the map opacity setting's alpha of the popup's background, over
    /// the whole view.
    static func mapGround(opacity: Double) -> NSColor {
        BarTheme.popupBackground.withAlphaComponent(CGFloat(opacity))
    }
    /// The fill of one window's outline at `opacity`, the window opacity setting's alpha of the bar's button
    /// fill, which covers the windows drawn behind it. The line around it stays solid at any opacity.
    static func outlineFill(opacity: Double) -> NSColor {
        BarTheme.buttonFill.withAlphaComponent(CGFloat(opacity))
    }
    /// The line around one window's outline: the pale grey the bar's edit mode draws a spacer with.
    static let outlineLine = BarTheme.editOutline
    /// The width of one window's outline, in points.
    static let outlineLineWidth: CGFloat = 1
    /// The corner radius of one window's outline.
    static let outlineCornerRadius: CGFloat = 3
    /// The line of the front app's windows: the blue a bar switch takes while it is on.
    static let frontAppLine = BarTheme.toggleOnFill
    /// The front app's outline width, thicker than the rest, so width tells as much as colour.
    static let frontAppLineWidth: CGFloat = 2
    /// The smallest side a window's outline is drawn at: a tiny window stays a shape, not a hairline.
    static let outlineMinimumSide: CGFloat = 1
    /// The space between an app's icon and the app's name under it.
    static let iconNameGap: CGFloat = 2
    /// The room kept at each side of an app's name, so a long name never touches its outline.
    static let nameHorizontalInset: CGFloat = 4
    /// The font an app's name is drawn in on the map.
    static let nameFont = BarTheme.popupMessageFont
    /// The colour an app's name is drawn in on the map.
    static let nameColour = BarTheme.popupText
    /// The font of the note in the map, shown while Accessibility is not granted and no windows can be read.
    static let noteFont = BarTheme.popupMessageFont
    /// The colour of the note in the map.
    static let noteColour = BarTheme.popupText
    /// The plate behind the note in the map: the popup's background at the map's default opacity, like the
    /// strip's ground and not following the two opacity settings, so the words of the note stay readable on
    /// a map the user has faded.
    static let notePlate = BarTheme.popupBackground.withAlphaComponent(CGFloat(MiniScreenOpacity.defaultMap))

    /// The radius of the panel's outer corners, drawn on the strip side of the panel only.
    static let panelCornerRadius = BarTheme.buttonCornerRadius
    /// The point size of the hide button's chevron.
    static let chevronPointSize = BarTheme.symbolPointSize
    /// The colour of the hide button's chevron.
    static let chevronColour = BarTheme.foreground
    /// The colour of the resize grip's lines at the top of the strip.
    static let gripColour = BarTheme.editGripFill
    /// The width of one line of the resize grip, in points.
    static let gripLineWidth: CGFloat = 1.5
    /// How many lines the resize grip draws.
    static let gripLineCount = 3
    /// The distance between two lines of the resize grip, in points.
    static let gripLineSpacing: CGFloat = 4
    /// How far the grip's lines start in from the corner of the strip, in points.
    static let gripInset: CGFloat = 5
    /// The opacity of the notch, low so the notch stays a hint at the edge of the screen.
    static let notchFillAlpha: CGFloat = 0.25
    /// The colour of the notch: the white ink of the bar at that opacity.
    static let notchColour = BarTheme.foreground.withAlphaComponent(notchFillAlpha)
    /// The radius of the notch's corners.
    static let notchCornerRadius: CGFloat = 3

    /// The name of the map's group of window outlines, as VoiceOver reads it.
    static let mapAccessibilityName = "Mini screen"
    /// The name of the button that hides the panel.
    static let hideAccessibilityName = "Hide Mini Screen"
    /// The name of the notch, which brings the panel back.
    static let showAccessibilityName = "Show Mini Screen"
    /// The note in the map while the app has no Accessibility permission, so no window list can be read.
    static let accessibilityMissingNote = "Allow Accessibility to use the mini screen."
}
