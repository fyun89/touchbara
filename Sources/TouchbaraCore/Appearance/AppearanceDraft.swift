/// The look of the bar the Appearance tab edits: the draft and the applied look side by side. Nothing reaches
/// the bar until Apply, so the tab can hold a pending change, draw the preview from the draft and throw
/// the change away with Revert. Pure, with no config file and no bar.
public struct AppearanceDraft: Equatable, Sendable {
    /// The look the bar shows now. Apply replaces it, Revert restores it, and it is the look a save writes.
    public private(set) var applied: Appearance
    /// The look the controls hold and the preview draws. Every setter edits this alone.
    public private(set) var current: Appearance

    /// A draft of the look the bar shows, so nothing is edited yet and the draft is clean.
    public init(applied: Appearance) {
        self.applied = applied
        self.current = applied
    }

    /// True while the draft differs from the look of the bar, so a change is pending.
    public var isDirty: Bool { current != applied }

    /// Apply is enabled exactly while a change is pending: disabled on a clean draft, and disabled again
    /// once a change is undone by hand, because the buttons follow the draft and not the history of edits.
    public var canApply: Bool { isDirty }

    /// Revert is enabled exactly while a change is pending, for the same reason as Apply.
    public var canRevert: Bool { isDirty }

    /// Sets the style of the draft. Both style branches are kept, so switching the style back brings
    /// the values of the other style back with it.
    public mutating func setStyle(_ style: Appearance.Style) {
        current = Appearance(
            style: style,
            classicColor: current.classicColor,
            classicOpacity: current.classicOpacity,
            glassTint: current.glassTint,
            labels: current.labels
        )
    }

    /// Sets the Classic colour of the draft, with every other field left as it is.
    public mutating func setClassicColor(_ colour: HexColor) {
        current = Appearance(
            style: current.style,
            classicColor: colour,
            classicOpacity: current.classicOpacity,
            glassTint: current.glassTint,
            labels: current.labels
        )
    }

    /// Sets the Classic opacity of the draft on a five percent step inside the range, with every other
    /// field left as it is.
    public mutating func setClassicOpacity(_ opacity: Double) {
        current = Appearance(
            style: current.style,
            classicColor: current.classicColor,
            classicOpacity: AppearanceRules.steppedOpacity(opacity),
            glassTint: current.glassTint,
            labels: current.labels
        )
    }

    /// Sets the glass tint of the draft, or no tint at all for untinted glass, with every other field
    /// left as it is.
    public mutating func setGlassTint(_ tint: HexColor?) {
        current = Appearance(
            style: current.style,
            classicColor: current.classicColor,
            classicOpacity: current.classicOpacity,
            glassTint: tint,
            labels: current.labels
        )
    }

    /// Turns the button labels of the draft on or off, with every other field left as it is.
    public mutating func setLabels(_ on: Bool) {
        current = Appearance(
            style: current.style,
            classicColor: current.classicColor,
            classicOpacity: current.classicOpacity,
            glassTint: current.glassTint,
            labels: on
        )
    }

    /// Puts the defaults into the draft (Restore Defaults). Nothing is written and `applied` is untouched,
    /// so a draft that holds the defaults is still dirty while the bar shows another look.
    public mutating func restoreDefaults() {
        current = Appearance.defaults
    }

    /// Throws the pending change away: the draft is back to the look of the bar and clean again.
    public mutating func revert() {
        current = applied
    }

    /// The look to write, or nil while the draft is clean and there is nothing new to write.
    public func valueToApply() -> Appearance? {
        isDirty ? current : nil
    }

    /// Records that the bar took the look, so the pending change is gone and the draft is clean.
    public mutating func didApply() {
        applied = current
    }
}
