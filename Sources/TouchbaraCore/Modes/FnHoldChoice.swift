/// The choice that holding fn shows, `bar.fnHold`: one group, which fn shows while the bar has it, or the next group
/// in the list, which fn steps to as it does without a chosen group. The file holds the id of the group, or the word
/// `nextGroup`. That word is never a group id (`GroupID` has no capital letters), so the two never mix.
///
/// `effective(_:in:)` gives the choice the bar acts on: a chosen group the bar lacks falls back to Function Keys, and
/// then to the next group, so holding fn always shows a group the bar has.
public enum FnHoldChoice: Equatable, Sendable {
    /// Holding fn shows this group while the bar has it.
    case group(GroupID)
    /// Holding fn steps to the next group in the list, as it does with no chosen group.
    case nextGroup

    /// The word the file uses for the next-group choice.
    private static let nextGroupWord = "nextGroup"

    /// The choice the file text names: the word `nextGroup`, or a group id. Nil for any other text, such as a
    /// spelling of the word that is off, a name with a space, or the empty text.
    ///
    /// - Parameter fileText: the text the file holds for `bar.fnHold`.
    public init?(fileText: String) {
        if fileText == Self.nextGroupWord {
            self = .nextGroup
            return
        }
        guard let id = GroupID(fileText) else { return nil }
        self = .group(id)
    }

    /// The text the file holds for this choice: the word `nextGroup`, or the id of the group.
    public var fileText: String {
        switch self {
        case .group(let id):
            return id.rawValue
        case .nextGroup:
            return Self.nextGroupWord
        }
    }

    /// The choice the bar acts on. A stored group the list holds stays. A stored group the list lacks falls back to
    /// Function Keys when the list holds that group, and otherwise to the next group. The next-group choice stays as
    /// it is, whatever the list holds.
    ///
    /// - Parameters:
    ///   - stored: the choice the document holds, as the file gives it.
    ///   - groupIDs: the ids of the groups of the document, in menu order.
    public static func effective(_ stored: FnHoldChoice, in groupIDs: [GroupID]) -> FnHoldChoice {
        switch stored {
        case .nextGroup:
            return .nextGroup
        case .group(let id) where groupIDs.contains(id):
            return .group(id)
        case .group:
            let functionKeys = PrebuiltGroups.functionKeys.id
            return groupIDs.contains(functionKeys) ? .group(functionKeys) : .nextGroup
        }
    }

    /// The choice the bar acts on for holding fn, given the groups of the document. Only a group that may be chosen
    /// for holding fn is listed, so a copy of an app that holds a button working only with that app in front falls
    /// back as a missing group does: to Function Keys, and then to the next group. The skip is silent, with no warning.
    ///
    /// - Parameters:
    ///   - stored: the choice the document holds, as the file gives it.
    ///   - groups: the groups of the document, in menu order.
    public static func effectiveChoice(_ stored: FnHoldChoice, in groups: [BarGroup]) -> FnHoldChoice {
        let shownWhileHeld = groups.filter { AppGroupChoice.allows($0, for: .holdingFn) }.map(\.id)
        return effective(stored, in: shownWhileHeld)
    }
}
