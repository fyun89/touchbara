import Foundation

/// The missing targets of the user-placed "go to group" buttons, in the words of `GroupTarget.resolve`.
/// Core only finds them; the menu lists them and the bar draws the button with the message of its own
/// target.
public enum SwitchTargets {
    /// Nil unless `item` is a `.button(.switchGroup(id))` item whose id no group in `groups` has, and then
    /// the message of `GroupTarget`. A button whose target is its own group, or any other group that
    /// exists, gives nil. Any item kind other than a switchGroup button gives nil.
    public static func missingMessage(for item: BarItem, in groups: [BarGroup]) -> String? {
        guard case .button(.switchGroup(let target)) = item.kind else { return nil }
        guard case .missing(let message) = GroupTarget.resolve(target, in: groups) else { return nil }
        return message
    }

    /// The distinct missing-target messages of `items`, in order of first appearance. Two buttons that name
    /// the same missing group give ONE message; two different missing groups give two.
    public static func missingMessages(in items: [BarItem], groups: [BarGroup]) -> [String] {
        var messages: [String] = []
        for item in items {
            guard let message = missingMessage(for: item, in: groups) else { continue }
            if !messages.contains(message) {
                messages.append(message)
            }
        }
        return messages
    }
}
