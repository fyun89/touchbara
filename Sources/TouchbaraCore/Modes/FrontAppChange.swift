/// Whether a report of the app in front changes the view list of the bar. Touchbara in front changes nothing: its own
/// windows take the focus and give it back, and the app behind them keeps its views, which is the matrix's "focus to
/// Touchbara" row. No view list is built for Touchbara, so Settings or an alert never takes an app view away.
///
/// `FrontAppTracker` tells Touchbara apart by its process id. The bar's controller is given only the bundle id of the
/// app in front, so this rule is the second line: it refuses a report that carries Touchbara's own bundle id.
public enum FrontAppChange {
    /// Decides whether a report changes the views.
    ///
    /// - Parameters:
    ///   - bundleID: the bundle id of the app in front, or nil when that app has none.
    ///   - ownBundleID: the bundle id of Touchbara, or nil when it is not known.
    /// - Returns: false only when the report carries Touchbara's own bundle id. Every other report changes the
    ///   views: a nil report, since the app that left must go, and any report while Touchbara's id is not known.
    public static func changesViews(bundleID: String?, ownBundleID: String?) -> Bool {
        guard let bundleID, let ownBundleID else { return true }
        return bundleID != ownBundleID
    }
}
