/// The rules of the Appearance tab: how the opacity slider steps and what it may hold, which `OpacityScale`
/// holds for both opacity sliders in the app, when a bar button keeps its title with the labels off, when the
/// note about a light Classic colour shows, and when the tint well takes clicks. Pure, so the tab holds no
/// rule of its own.
public enum AppearanceRules {
    /// The note under the Classic colour when that colour is light, in the words the tab shows.
    public static let lightColourNote = "Light colours make text on the bar hard to read."

    /// The opacity on a five percent step inside `Appearance.classicOpacityRange`.
    ///
    /// `OpacityScale.stepped` holds this rule, so the Classic bar slider and the two mini screen sliders offer the
    /// same steps. The tab's own default opacity stands in for a value that is not a number, so a broken
    /// reading never reaches the config file, which cannot hold a value outside the range.
    public static func steppedOpacity(_ value: Double) -> Double {
        OpacityScale.stepped(value, fallback: Appearance.defaults.classicOpacity)
    }

    /// The opacity as a whole number of percent, the number under the slider: `OpacityScale.percent`.
    public static func opacityPercent(_ opacity: Double) -> Int {
        OpacityScale.percent(opacity)
    }

    /// The opacity as the text under the slider: `OpacityScale.text`, the percent, one normal space and the
    /// percent sign.
    public static func opacityText(_ opacity: Double) -> String {
        OpacityScale.text(opacity)
    }

    /// Whether a bar button shows its title.
    ///
    /// With the labels on, every button keeps its title. With the labels off, a button that has a symbol the
    /// system knows shows the symbol only, and a button without a known symbol keeps its title, because the
    /// title is its only label. The group switch asks this too (`GroupSwitchLook.drawnTitle`), so its name
    /// hides with the labels off the same way. Its tooltip and accessible name keep the whole name.
    public static func showsTitle(symbolKnown: Bool, labelsOn: Bool) -> Bool {
        labelsOn || !symbolKnown
    }

    /// Whether the note about a light colour shows: only for a classic bar whose colour is light. A
    /// glass bar does not show the Classic colour, so its colour says nothing about readability.
    public static func showsLightColourNote(_ appearance: Appearance) -> Bool {
        appearance.style == .classic && appearance.classicColor.isLight
    }

    /// Whether the tint well of the Liquid Glass row takes clicks: only for a glass bar that has a tint. "No tint"
    /// ticked means the glass has no tint, so the well is off, and lifting "No tint" turns it on again with the
    /// tint the well holds.
    public static func tintWellEnabled(_ appearance: Appearance) -> Bool {
        appearance.style == .glass && appearance.glassTint != nil
    }
}
