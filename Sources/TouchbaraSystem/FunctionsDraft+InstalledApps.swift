import Foundation
import TouchbaraCore

extension FunctionsDraft {
    /// Shows `app` on the shown group after the item `id`, as an Open App button with the app's icon.
    /// It is an edit of the draft like any Show, so Save writes it. A bar with no room refuses it with the
    /// bar-full note and the draft stays as it was. Returns the id of the button shown, or nil when the draft refuses
    /// the app or no draft is loaded, so that the tab can select the row of that button.
    public func showInstalledApp(_ app: InstalledAppEntry, after id: String?, width: ButtonWidth) -> String? {
        let placed = session?.installedAppButtonID(for: app, width: width)
        let applied = apply { $0.showInstalledApp(app, after: id, width: width) }
        return applied ? placed : nil
    }

    /// Shows `app` at place `index` among the items of the shown group, as a drop at a place does.
    /// It is an edit of the draft like any Show, so Save writes it. A bar with no room refuses it with the bar-full
    /// note and the draft stays as it was. Returns the id of the button shown, or nil when the draft refuses the app
    /// or no draft is loaded, so that the tab can select the row of that button.
    public func showInstalledApp(_ app: InstalledAppEntry, at index: Int, width: ButtonWidth) -> String? {
        let placed = session?.installedAppButtonID(for: app, width: width)
        let applied = apply { $0.showInstalledApp(app, at: index, width: width) }
        return applied ? placed : nil
    }
}
