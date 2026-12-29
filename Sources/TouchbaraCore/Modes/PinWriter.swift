/// Writes the pin of one app: the view the bar returns to for that app. The pin goes through
/// `AppChoiceWriter` and the one rule, `AppChoiceRule`, so a view other than the app's normal view is
/// saved for the app, and the normal view deletes the app's entry. The bar's own main view is never
/// written here: `DefaultGroupWriter` owns it, and the bar pin never sets it.
public enum PinWriter: Sendable {
    /// Pins `view` for the app `appKey` through `owner.update` and answers with the owner's outcome and
    /// the operation it decided on the owner's document.
    ///
    /// A group that the owner's document does not have, or that the app may not pin, is refused before the owner
    /// is asked, so nothing is read or written for it. The app view is not a group of the file, and it is pinned
    /// for the app alone. Every other answer is the owner's: unchanged, written, or the hold that keeps the pin in
    /// memory for a later write.
    ///
    /// - Parameters:
    ///   - view: the view to pin: a group of the file, or the app view.
    ///   - appKey: the bundle id of the app in front, which the pin is for.
    ///   - owner: the owner of config.json, which holds the document and writes the file.
    @discardableResult
    public static func pin(
        _ view: GroupID, appKey: String, owner: ConfigOwner
    ) -> ChoiceReport<AppChoiceOperation> {
        if let reason = refusalReason(for: view, appKey: appKey, in: owner.document) {
            return ChoiceReport(outcome: .refused(message: reason), operation: .leave)
        }
        return ChoiceReport.write(
            through: owner, nothing: .leave,
            decide: { AppChoiceRule.operation(for: view, bundleID: appKey, in: $0) },
            apply: { document, operation in operation.apply(to: &document, bundleID: appKey) })
    }

    /// The reason the pin of `view` for `appKey` is refused before the owner is asked: a group the document lacks,
    /// or a group the app may not pin, such as a copy of another app. The app view is never refused here.
    private static func refusalReason(
        for view: GroupID, appKey: String, in document: ConfigDocument
    ) -> String? {
        guard view != GroupID.appView else { return nil }
        return ChoiceRefusal.missingGroup(view, in: document)
            ?? ChoiceRefusal.restriction(view, for: .pin(bundleID: appKey), in: document)
    }
}
