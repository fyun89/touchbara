/// The one rule for when Edit Bar may start, used by the menu item and by the start action. Pure. It starts when the
/// config file can be used, no edit is running, and no full screen window covers the display.
public enum EditStartRule {
    public static func canStart(fileProblem: String?, isEditing: Bool, fullScreenCovered: Bool) -> Bool {
        fileProblem == nil && !isEditing && !fullScreenCovered
    }
}
