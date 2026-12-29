/// What an Edit Bar save writes, refuses and pins for the app's copy.
/// Pure: every answer follows from the open session, the entry Edit Bar opened and whether the save is a
/// signal's, so no file, no clock and no owner is read here.
///
/// A user save, which is Done, a question's Save and quit's Save, writes the draft (`documentToSave`), is refused
/// when the copy cannot fit (`saveRefusal`), and pins the app to the copy. A signal save cannot wait for an
/// answer: it writes what fits (`documentForSignalSave`), is never refused and pins nothing.
public enum AppEditSave {
    /// The document a save writes.
    ///
    /// - Parameters:
    ///   - session: the open Edit Bar session.
    ///   - isSignal: true for a save a signal asks for, false for Done, a question's Save and quit's Save.
    /// - Returns: `documentForSignalSave` for a signal, else `documentToSave`.
    public static func document(of session: EditSession, isSignal: Bool) -> ConfigDocument {
        isSignal ? session.documentForSignalSave : session.documentToSave
    }

    /// The refusal of a save, or nil when it may go on. Only a user save is refused, because a signal
    /// save writes what fits and cannot wait for an answer.
    ///
    /// - Parameters:
    ///   - session: the open Edit Bar session.
    ///   - isSignal: true for a save a signal asks for.
    /// - Returns: `tooManyGroups` when a user save would write more groups than the limit allows, else nil.
    public static func refusal(of session: EditSession, isSignal: Bool) -> GroupRefusal? {
        isSignal ? nil : session.saveRefusal
    }

    /// The app pin a save makes, or nil.
    ///
    /// - A signal save pins nothing.
    /// - The app tab pins its app to its copy once the copy has changed, which is `appPin`, and only while the document
    ///   holds the copy, so a pin is never written beside a document that dropped it.
    /// - An existing copy's tab pins its app to the copy on every Done, even with no change, and shows it, while
    ///   the document still holds the copy.
    /// - A plain group pins nothing.
    ///
    /// - Parameters:
    ///   - entry: the entry Edit Bar opened.
    ///   - session: the open Edit Bar session.
    ///   - document: the document the save writes, from `document(of:isSignal:)`.
    ///   - isSignal: true for a save a signal asks for.
    /// - Returns: the pin the save carries to the owner, or nil.
    public static func pin(
        for entry: AppEditEntry, in session: EditSession, document: ConfigDocument, isSignal: Bool
    ) -> ConfigOwner.AppPin? {
        guard !isSignal else { return nil }
        switch entry {
        case .appTab:
            guard let pin = session.appPin, document.groups.contains(where: { $0.id == pin.view }) else {
                return nil
            }
            return pin
        case .copyTab(let copy):
            guard let group = document.groups.first(where: { $0.id == copy }), let bundleID = group.app else {
                return nil
            }
            return ConfigOwner.AppPin(bundleID: bundleID, view: copy)
        case .group:
            return nil
        }
    }

    /// True when `document` holds the copy of the session's app tab, so the save wrote the copy the tab made.
    ///
    /// - Parameters:
    ///   - session: the open Edit Bar session.
    ///   - document: the document the save writes.
    /// - Returns: true when the app tab's copy is in `document`; false when the session holds no app tab or the copy is
    ///   left out.
    public static func writesAppTab(of session: EditSession, document: ConfigDocument) -> Bool {
        guard let copy = session.appTabID else { return false }
        return document.groups.contains { $0.id == copy }
    }
}
