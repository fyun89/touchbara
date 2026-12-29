import AppKit
import TouchbaraCore

/// The width measure of the builder's buttons: the title is measured at the bar's own font, and the width
/// of the icon is given by the caller. The button sheet and the Show of an installed app use the same measure, so one
/// app button gets the same width in both places. Main thread only.
enum BuilderWidthMeasure {
    /// The measure for a button whose icon is `iconWidth` points wide.
    static func width(iconWidth: CGFloat) -> ButtonWidth {
        ButtonWidth(
            titleWidth: { title in MainActor.assumeIsolated { BarButtonCell.titleSize(title).width } },
            iconWidth: iconWidth, gap: BarMargins.gap)
    }
}
