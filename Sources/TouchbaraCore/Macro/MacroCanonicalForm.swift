import Foundation

/// The bytes that a macro button's approval covers: the action in its file form with sorted keys, and the Works in
/// list sorted and without repeats. Two buttons with equal bytes do the same thing in the same apps, so a harmless
/// reorder of the list keeps an approval, and any other change to the action or the list does not.
public enum MacroCanonicalForm {
    /// The canonical bytes of `action` for the Works in list `worksIn`. Encoding this fixed shape cannot fail, so a
    /// failure is a programming error.
    public static func bytes(of action: BarAction, worksIn: [String]) -> Data {
        let form = Form(action: action, worksIn: Set(worksIn).sorted())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            return try encoder.encode(form)
        } catch {
            preconditionFailure("The canonical form of a macro always encodes: \(error)")
        }
    }

    /// The shape that is encoded: the action, and the sorted list of apps.
    private struct Form: Encodable {
        let action: BarAction
        let worksIn: [String]
    }
}
