/// What the last save of the apps list left under the list: the line that says why the changes are not in the file,
/// and the stop it leaves for the next quit or leave. Pure.
///
/// A save that did not finish holds the next quit or leave to one stop. The stop stands until a save writes the
/// file, since only a written save gets the change into the file. Nothing else ends it: a pick, a removal, Cancel,
/// a Discard and a rebase after a bar change leave the stop and its line where they are. While the stop stands the
/// list counts as holding a change, so the quit and leave questions ask. A Save that does not write the file answers
/// no, which stops that quit or leave once with the line on screen, and the next one asks again. A Discard always
/// lets its quit or leave go on, and the stop stays.
public struct AppChoicesLastSave: Equatable, Sendable {
    /// The line under the list: why the changes are not in the file, or nil when no stop stands.
    public private(set) var line: String?
    /// True while a stop stands. Until a save writes the file, each quit or leave that asks about the list is held
    /// by it.
    public private(set) var stopStands: Bool

    /// Nothing has been saved yet: no line and no stop.
    public init() {
        line = nil
        stopStands = false
    }

    /// Records the end of a save from its report. A save that wrote the file ends the stop and its line. A save
    /// that did not finish sets both from its own report. A save that finished without writing the file leaves a
    /// standing stop and its line as they were, since the change is still only in memory.
    ///
    /// - Parameter report: what the save did, read from the answer of the owner.
    public mutating func saveEnded(_ report: AppChoicesSaveReport) {
        if report.wroteFile {
            line = nil
            stopStands = false
        } else if !report.finished {
            line = report.line
            stopStands = true
        }
    }

    /// Whether a quit or a leave that asked about the list may go on after its Save: true when no stop stands.
    public var letsQuitOrLeaveGoOn: Bool {
        !stopStands
    }

    /// Whether the list holds something a quit or a leave has to ask about: a change held in the list, or a standing
    /// stop.
    ///
    /// - Parameter heldCount: the number of changes the list holds.
    public func holdsChanges(heldCount: Int) -> Bool {
        heldCount > 0 || stopStands
    }

    /// The caption under the list: the words for the held changes, the line of a standing stop, or both with the
    /// count first, so the count stays readable when the line runs long. Empty when neither is there.
    ///
    /// - Parameter changeWords: the held-change words, such as "2 changes not saved", or nil when none is held.
    public func caption(changeWords: String?) -> String {
        switch (changeWords, line) {
        case (let words?, let note?):
            return words + ". " + note
        case (let words?, nil):
            return words
        case (nil, let note?):
            return note
        case (nil, nil):
            return ""
        }
    }
}
