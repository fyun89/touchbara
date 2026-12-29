/// The plain words that say why a change is not in the config file. The Appearance line and the apps list line both
/// use them, so one reason reads the same in each place. Pure.
enum ConfigHoldWords {
    /// The line for a change of `subject`, such as "the appearance", that the owner keeps in memory for `reason`: the
    /// fixed opening, the sentence for the reason, then `ending`, which says how long the change lasts.
    static func heldLine(_ reason: ConfigHoldReason, subject: String, ending: String) -> String {
        "The file was not changed. " + sentence(for: reason, subject: subject) + " " + ending
    }

    /// The sentence that says why the file was not changed, in the words the tabs show. A failed write names `subject`.
    static func sentence(for reason: ConfigHoldReason, subject: String) -> String {
        switch reason {
        case .blocked(let message), .fileUnusable(let message), .unreadable(let message):
            return withStop(message)
        case .fileHasWarnings:
            return "The file holds a value Touchbara cannot use, and a save would overwrite it."
        case .fileChanged:
            return "The file was changed by another program."
        case .writeFailed(let message):
            return couldNotSave(subject: subject, message: message)
        }
    }

    /// The line that says a save of `subject` failed, with `message` and a full stop after it.
    static func couldNotSave(subject: String, message: String) -> String {
        "Could not save \(subject). " + withStop(message)
    }

    /// `message` with a full stop at the end, unless it already ends in a full stop, an exclamation mark or a question
    /// mark, so a message of its own never gains a second full stop.
    static func withStop(_ message: String) -> String {
        let stops = [".", "!", "?"]
        return stops.contains(where: { message.hasSuffix($0) }) ? message : message + "."
    }
}
