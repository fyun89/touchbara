/// What kind of control a bar item is.
public enum ItemKind: Equatable, Sendable {
    /// A press button that performs an action.
    case button(BarAction)
    /// An on/off control for a flag setting.
    case toggle(SettingID)
    /// A slider for a level setting.
    case slider(SettingID)
    /// A gap with no content.
    case spacer

    /// The width used when the config gives none.
    public var defaultWidth: ItemWidth {
        switch self {
        case .button, .toggle:
            return .fixed(ItemDefaults.buttonWidth)
        case .slider:
            return .flexible(minimum: ItemDefaults.sliderMinimum, preferred: ItemDefaults.sliderPreferred)
        case .spacer:
            return .fixed(ItemDefaults.spacerWidth)
        }
    }
}
