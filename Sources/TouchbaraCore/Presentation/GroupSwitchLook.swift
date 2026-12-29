/// What the group switch on the bar shows for the group it leads to: its words and its icon names. Drawing
/// the cell (cutting a long name, the hover, the accessibility) is the app's job; this is the data it draws
/// from.
public struct GroupSwitchLook: Equatable, Sendable {
    /// The target group's full name. The cell cuts it with an ellipsis; this value is never shortened.
    public let title: String
    /// `GroupIcon.candidates(for: target.symbol)`.
    public let symbolCandidates: [String]
    /// "Switch to <name>" with the full name. Used as tooltip and as accessible name.
    public let tooltip: String
    /// The same text as `tooltip`.
    public let accessibilityLabel: String

    /// Collects the words and the icon names of the group `target` the switch leads to.
    public init(target: BarGroup) {
        title = target.name
        symbolCandidates = GroupIcon.candidates(for: target.symbol)
        tooltip = "Switch to \(target.name)"
        accessibilityLabel = tooltip
    }

    /// The name the switch draws on the bar, with the labels on or off as `labelsOn` says, and `symbolKnown` says
    /// whether the system knows the switch's symbol. It is `title`, except that with the labels off and a known
    /// symbol the switch shows its icon alone, so the name is "". That is the rule every other button follows
    /// (`AppearanceRules.showsTitle`). `tooltip` and `accessibilityLabel` keep the whole name either way.
    public func drawnTitle(labelsOn: Bool, symbolKnown: Bool) -> String {
        AppearanceRules.showsTitle(symbolKnown: symbolKnown, labelsOn: labelsOn) ? title : ""
    }
}
