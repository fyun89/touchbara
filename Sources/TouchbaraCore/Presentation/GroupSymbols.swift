/// The SF Symbol names the group icon grid offers. Every name here is a symbol the system knows on macOS 27,
/// so no tile of the grid names an icon the bar cannot draw. Which name a group ends up with is the app's
/// job: it tries `GroupIcon.candidates(for:)` and takes the first symbol the system knows.
public enum GroupSymbols {
    /// The symbols the group icon grid offers, in the order the grid shows them: the default icon and the two
    /// prebuilt icons, `keyboard` and `music.note`, are in the list. No name occurs twice, so no two tiles
    /// offer the same icon.
    public static let all: [String] = [
        "square.grid.2x2", "keyboard", "music.note", "star", "hammer", "paintbrush", "globe", "terminal",
        "house", "heart", "bolt", "flame", "book", "camera", "gamecontroller", "gearshape", "pencil",
        "envelope", "calendar", "folder", "film", "mic", "cart", "briefcase", "moon", "lightbulb", "bell",
        "cloud", "wrench", "bookmark"
    ]
}
