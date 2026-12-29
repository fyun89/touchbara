/// The words Edit Bar shows under the tabs for the view it opens: the line of an app tab that
/// holds no copy yet, the line of the app's own copy, the line of a locked app tab, the sentence about the
/// buttons the bar leaves out, the hover line of a swap and the refusal at a full list. Pure words and no
/// state: every sentence follows from the app in front, the name the copy takes, how many buttons are left
/// off the bar and how the tab was locked, so no session, no clock and no file is read here.
///
/// Each sentence of these words lives in one place, so the popup under the tabs, the tiles and the refusal
/// all say the same thing, and `line(for:...)` is the one place that picks a line from the entry Edit Bar
/// opens (`AppEditEntry`). Two sentences live elsewhere and are not copied here: the bar-full note, which is
/// `EditRefusalNote.fullBar`, and the question "Save changes to the bar?", which the App target shows in
/// `EditPopupView` and `FunctionsLeaveSheet`. A group on screen shows no line, since a group is no copy of
/// an app and has no app's name to say. The group count is read from `GroupLimits` and never typed, and
/// `fullList` is `GroupControls.fullListNote` itself, so the Functions tab and Edit Bar cannot disagree about
/// the limit.
public enum AppEditWords: Sendable {
    /// The line an app tab shows before it saves: the group the save writes, and the app that copy serves
    /// while it is in front.
    ///
    /// - Parameters:
    ///   - appName: the name of the app whose built-in view is in front.
    ///   - copyName: the name the new copy takes, which is the app's own name while that name is free.
    /// - Returns: the sentence under the app tab.
    public static func newCopy(appName: String, copyName: String) -> String {
        "Saves as a new group, \"\(copyName)\", used while \(appName) is in front."
    }

    /// The line the app's own copy shows: where the edits are saved, and not in the app's built-in view.
    ///
    /// - Parameter appName: the name of the app the copy is of.
    /// - Returns: the sentence under the copy's tab.
    public static func ownGroup(appName: String) -> String {
        "\(appName)'s own group is open. Changes are saved there."
    }

    /// The line a locked app tab shows: why the tab has nothing to change, and the place that frees a group.
    ///
    /// - Parameter appName: the name of the app whose buttons are locked, or `"this app"` where no app name
    ///   is at hand, as `EditRefusalNote` passes it.
    /// - Returns: the sentence under the locked app tab, with the group count read from `GroupLimits`.
    public static func locked(appName: String) -> String {
        let allowed = GroupLimits.countRange.upperBound
        return "All \(allowed) groups are in use. "
            + "Delete a group in Settings to change \(appName)'s buttons."
    }

    /// The sentence about the buttons the bar leaves out, or nil when it leaves none.
    ///
    /// - Parameter count: how many buttons are not on the bar. A count of 0 or less shows no sentence, since
    ///   a bar holds every button then and no bar can hold less than none.
    /// - Returns: the sentence that counts the buttons and names the swap, in the singular with one button,
    ///   else nil.
    public static func leftovers(count: Int) -> String? {
        guard count > 0 else { return nil }
        return leftoverSubject(count) + " Drag one onto a button to swap."
    }

    /// The line a tile shows while it hovers the button a swap would take over.
    ///
    /// - Parameter name: the title of the button the drop replaces.
    /// - Returns: the hover sentence.
    public static func swap(with name: String) -> String {
        "Release to swap with \(name)."
    }

    /// The refusal at a full list, which is `GroupControls.fullListNote` itself, so the Functions tab and
    /// Edit Bar refuse an add with one sentence and cannot disagree about the limit.
    public static let fullList: String = GroupControls.fullListNote

    /// The line Edit Bar shows under the tabs for `entry`, or nil when the entry shows none.
    ///
    /// First match wins:
    /// 1. `.appTab` with `isLocked`: `locked(appName:)` alone, since a locked tab offers no swap and the
    ///    leftovers sentence would promise a drag that does nothing;
    /// 2. `.appTab` otherwise: `newCopy(appName:copyName:)`, with the leftovers sentence behind it when the
    ///    bar leaves buttons out;
    /// 3. `.copyTab`: `ownGroup(appName:)`, with the leftovers sentence behind it when the bar leaves
    ///    buttons out, and `isLocked` and `copyName` ignored, since a copy that exists is never locked;
    /// 4. `.group`: nil, since a group is no copy of an app and has no app's name to say.
    ///
    /// - Parameters:
    ///   - entry: the view Edit Bar opened.
    ///   - appName: the name of the app in front.
    ///   - copyName: the name the new copy of that app takes.
    ///   - leftoverCount: how many buttons are not on the bar.
    ///   - isLocked: true when every group is in use, so the app tab can change nothing.
    /// - Returns: the line under the tabs, or nil when `entry` shows none.
    public static func line(
        for entry: AppEditEntry, appName: String, copyName: String, leftoverCount: Int, isLocked: Bool
    ) -> String? {
        switch entry {
        case .appTab:
            return appTabLine(
                appName: appName, copyName: copyName, leftoverCount: leftoverCount, isLocked: isLocked)
        case .copyTab:
            return copyTabLine(appName: appName, leftoverCount: leftoverCount)
        case .group:
            return nil
        }
    }

    /// The line an app tab shows: the locked line when every group is in use, and the new copy line behind
    /// it by the leftovers sentence when the bar leaves buttons out and the tab is not locked.
    ///
    /// - Parameters:
    ///   - appName: the name of the app in front.
    ///   - copyName: the name the new copy of that app takes.
    ///   - leftoverCount: how many buttons are not on the bar.
    ///   - isLocked: true when every group is in use, so the tab offers no save and no swap.
    /// - Returns: the line under the app tab.
    private static func appTabLine(
        appName: String, copyName: String, leftoverCount: Int, isLocked: Bool
    ) -> String {
        guard !isLocked else { return locked(appName: appName) }
        return joining(newCopy(appName: appName, copyName: copyName), leftovers(count: leftoverCount))
    }

    /// The line a copy's tab shows: where the changes are saved, behind which the leftovers sentence comes
    /// when the bar leaves buttons out. A copy that exists is never locked, so no lock is asked of it.
    ///
    /// - Parameters:
    ///   - appName: the name of the app the copy is of.
    ///   - leftoverCount: how many buttons are not on the bar.
    /// - Returns: the line under the copy's tab.
    private static func copyTabLine(appName: String, leftoverCount: Int) -> String {
        joining(ownGroup(appName: appName), leftovers(count: leftoverCount))
    }

    /// `line` with `leftovers` behind it, joined by the one space that keeps the two sentences apart, or
    /// `line` alone when there are no leftovers to say about.
    ///
    /// - Parameters:
    ///   - line: the line the tab shows either way.
    ///   - leftovers: the sentence about the buttons the bar leaves out, or nil when it leaves none.
    /// - Returns: the two sentences on one line, or `line` alone.
    private static func joining(_ line: String, _ leftovers: String?) -> String {
        guard let leftovers else { return line }
        return line + " " + leftovers
    }

    /// The counted half of the leftovers sentence, which takes the singular with one button.
    ///
    /// - Parameter count: how many buttons are not on the bar, above none.
    /// - Returns: the half of the sentence that counts the buttons.
    private static func leftoverSubject(_ count: Int) -> String {
        count == 1 ? "1 button is not on the bar." : "\(count) buttons are not on the bar."
    }
}
