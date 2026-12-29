import AppKit
import TouchbaraCore

/// What the Appearance tab takes from the app: the look the bar shows, why the config file cannot be used,
/// and the way to apply a look. The coordinator implements it, so the tab never touches the config owner.
protocol AppearanceSettingsHost: AnyObject {
    /// The look the bar shows now: the appearance the config owner holds.
    var appliedAppearance: Appearance { get }
    /// The plain reason the config file cannot be used now, or nil when it can be (it is read each time).
    var fileProblem: String? { get }
    /// Applies `appearance`: writes it through the config owner and makes the bar take it. The report says
    /// whether the bar took the look and the line to show under the buttons.
    func applyAppearance(_ appearance: Appearance) -> AppearanceApplyReport
    /// Opens the folder that holds config.json.
    func openConfigFolder()
}
