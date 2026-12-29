/// What a button shows in place of an SF Symbol: the icon of the app it opens, or a picture file kept in `images/`
/// beside the config file. The config form is in `BarItem+Coding.swift`.
public enum ItemImage: Equatable, Sendable {
    /// The icon of the app the button opens.
    case appIcon
    /// A picture file in `images/`, named by its file name.
    case picture(String)
}
