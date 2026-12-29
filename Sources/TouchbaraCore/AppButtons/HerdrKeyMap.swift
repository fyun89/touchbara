import Foundation

/// The Herdr name of each key that an app command button presses, and the lookup of what Herdr's own keys
/// file says a key does. Touchbara reads only the file's `global` section, and it runs a command only when
/// the command table holds that command. A key that the file does not map keeps the command Herdr ships.
public enum HerdrKeyMap {
    /// The Herdr name of the key of each command button, by the key's virtual key code.
    private static let keyNames: [UInt16: String] = [30: "]", 48: "tab", 11: "b", 2: "d"]

    /// The Herdr name of a key chord, such as "cmd-shift-d", or nil when the chord is not one of the five.
    /// The modifiers come in Herdr's order: command, then control, then shift. A chord with option has no name
    /// here, because Touchbara does not know Herdr's name for option.
    ///
    /// - Parameters:
    ///   - keyCode: the virtual key code of the key.
    ///   - modifiers: the modifiers held with the key.
    /// - Returns: the Herdr name of the chord, or nil.
    public static func keyName(keyCode: UInt16, modifiers: Set<KeyModifier>) -> String? {
        guard let key = keyNames[keyCode], !modifiers.contains(.option) else {
            return nil
        }
        var parts: [String] = []
        if modifiers.contains(.command) {
            parts.append("cmd")
        }
        if modifiers.contains(.control) {
            parts.append("ctrl")
        }
        if modifiers.contains(.shift) {
            parts.append("shift")
        }
        parts.append(key)
        return parts.joined(separator: "-")
    }

    /// What Herdr's keys file says the key named `keyName` does.
    ///
    /// - Parameters:
    ///   - keyName: the Herdr name of the key, such as "cmd-d".
    ///   - text: the text of the keys file, or nil when the file could not be read.
    /// - Returns: the answer. `shippedDefault` when the file has no usable entry for the key.
    public static func lookup(keyName: String, in text: String?) -> HerdrKeyAnswer {
        guard let value = globalValue(of: keyName, in: text) else {
            return .shippedDefault
        }
        guard let command = value as? String, !command.allSatisfy(\.isWhitespace),
            command != "terminal", !command.hasPrefix("send:")
        else {
            return .notACommand
        }
        return commands.contains(command) ? .command(command) : .outsideSet(command)
    }

    /// The commands of the command table: the last argument of each row, such as "pane.split:down".
    private static var commands: Set<String> {
        Set(AppCommandTable.rows.compactMap { $0.arguments.last })
    }

    /// The value of `keyName` in the `global` section of the JSON object in `text`. Nil when there is no text,
    /// the text is not a JSON object, the object has no `global` object, or the section has no entry for the key.
    private static func globalValue(of keyName: String, in text: String?) -> Any? {
        guard let text, let data = text.data(using: .utf8),
            let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
            let global = root["global"] as? [String: Any]
        else {
            return nil
        }
        return global[keyName]
    }
}

/// What Herdr's keys file says one key does, as an app command button reads it.
public enum HerdrKeyAnswer: Equatable, Sendable {
    /// The key runs a command that the table holds, such as "pane.split:down". The button runs that command.
    case command(String)
    /// The key runs a command that the table does not hold. Touchbara never runs it, so the button is not
    /// offered.
    case outsideSet(String)
    /// The key sends text to a pane, opens a terminal, holds a value that is not text, or holds an empty or
    /// blank value. It is not a command, so the button is not offered.
    case notACommand
    /// The file is missing or unreadable, is not a JSON object with a `global` object, or has no entry for the
    /// key. The command that the table holds for the button runs, as Herdr ships it.
    case shippedDefault
}
