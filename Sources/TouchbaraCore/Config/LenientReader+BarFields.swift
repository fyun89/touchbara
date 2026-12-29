import Foundation

/// The readers of the seven `bar` fields beside the height. Each one follows the rule of the others:
/// a missing value or null takes the default with no warning, and a value of the wrong kind, or outside the
/// values the file allows, warns and takes the default for this run.
extension LenientReader {
    /// `bar.mainView`: a group id. Any other value gives no main view, and the bar keeps the group it had
    /// selected. Only the form of the id is checked here, not that a group has it.
    mutating func mainView(_ value: JSONValue?) -> GroupID? {
        guard let value, value != .null else { return nil }
        if case .string(let text) = value, let id = GroupID(text) { return id }
        let message =
            "\(ReaderText.subject(BarField.mainView, value)) is not a group id. "
            + "This run uses the group the bar had selected."
        warn(BarField.mainView, message)
        return nil
    }

    /// `bar.secondaryGroup`: a group id, read with the form check of `bar.mainView`. Any other value gives no
    /// Secondary Group, and this run keeps none.
    mutating func secondaryGroup(_ value: JSONValue?) -> GroupID? {
        guard let value, value != .null else { return nil }
        if case .string(let text) = value, let id = GroupID(text) { return id }
        let message =
            "\(ReaderText.subject(BarField.secondaryGroup, value)) is not a group id. "
            + "This run uses no saved Secondary Group."
        warn(BarField.secondaryGroup, message)
        return nil
    }

    /// `bar.appMainViews`: an object whose members are all text, the view name of each bundle id. A value of
    /// another kind, or an object with one member that is not text, gives the empty default as a whole, so a
    /// hand edit never applies in part.
    mutating func appMainViews(_ value: JSONValue?) -> [String: String] {
        guard let value, value != .null else { return [:] }
        guard case .object(let members) = value else {
            let message = "\(BarField.appMainViews) is not an object. This run uses no app views."
            warn(BarField.appMainViews, message)
            return [:]
        }
        var views: [String: String] = [:]
        for (bundleID, member) in members {
            guard case .string(let name) = member else {
                let message =
                    "\(BarField.appMainViews) member '\(ConfigDocument.echoed(bundleID))' is not text. "
                    + "This run uses no app views."
                warn(BarField.appMainViews, message)
                return [:]
            }
            views[bundleID] = name
        }
        return views
    }

    /// `bar.appViewsTakeOver`: true or false. Any other value takes the default, true.
    mutating func appViewsTakeOver(_ value: JSONValue?) -> Bool {
        let fallback = ConfigDocument.defaultAppViewsTakeOver
        guard let value, value != .null else { return fallback }
        if case .bool(let flag) = value { return flag }
        let message =
            "\(ReaderText.subject(BarField.appViewsTakeOver, value)) is not true or false. "
            + "This run uses true, so an app view takes over the bar."
        warn(BarField.appViewsTakeOver, message)
        return fallback
    }

    /// `bar.returnSeconds`: one of 5, 7, 10, 30 and 60. Any other value takes the default, 5.
    mutating func returnSeconds(_ value: JSONValue?) -> Int {
        let fallback = ConfigDocument.defaultReturnSeconds
        guard let value, value != .null else { return fallback }
        let choices = ConfigDocument.returnSecondsChoices
        if case .number(let number) = value, let seconds = Int(exactly: number), choices.contains(seconds) {
            return seconds
        }
        let allowed = choices.map(String.init).joined(separator: ", ")
        let message =
            "\(ReaderText.subject(BarField.returnSeconds, value)) is not one of \(allowed). "
            + "This run uses \(fallback)."
        warn(BarField.returnSeconds, message)
        return fallback
    }

    /// `bar.returnClicks`: `off`, `1`, `2` or `timer`, written as text. Any other value takes the default, 1.
    mutating func returnClicks(_ value: JSONValue?) -> ReturnClicks {
        let fallback = ConfigDocument.defaultReturnClicks
        guard let value, value != .null else { return fallback }
        if case .string(let word) = value, let clicks = ReturnClicks(rawValue: word) { return clicks }
        let message =
            "\(ReaderText.subject(BarField.returnClicks, value)) is not off, 1, 2 or timer. "
            + "This run uses \(fallback.rawValue)."
        warn(BarField.returnClicks, message)
        return fallback
    }

    /// `bar.fnHold`: a group id, or the word nextGroup. Any other value takes the default, Function Keys, and warns.
    /// Only the form of the text is checked here, not that a group has the id: the bar checks that at run time.
    mutating func fnHold(_ value: JSONValue?) -> FnHoldChoice {
        let fallback = ConfigDocument.defaultFnHold
        guard let value, value != .null else { return fallback }
        if case .string(let text) = value, let choice = FnHoldChoice(fileText: text) { return choice }
        let message =
            "\(ReaderText.subject(BarField.fnHold, value)) is not a group id or nextGroup. "
            + "This run uses \(PrebuiltGroups.functionKeys.name) if the file has it, else the next group."
        warn(BarField.fnHold, message)
        return fallback
    }
}

/// The field names the warnings of the seven `bar` fields use, each written once.
private enum BarField {
    static let mainView = "bar.mainView"
    static let secondaryGroup = "bar.secondaryGroup"
    static let appMainViews = "bar.appMainViews"
    static let appViewsTakeOver = "bar.appViewsTakeOver"
    static let returnSeconds = "bar.returnSeconds"
    static let returnClicks = "bar.returnClicks"
    static let fnHold = "bar.fnHold"
}
