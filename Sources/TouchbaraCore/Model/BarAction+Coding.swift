import Foundation

/// Readable JSON forms, for example `{"type":"keystroke","keyCode":53,"modifiers":["command"]}`,
/// `{"type":"mediaKey","key":"playPause"}`, `{"type":"openURL","url":"file:///Applications/Safari.app"}`,
/// `{"type":"switchGroup","group":"media-keys"}`, `{"type":"typeText","text":"Approve"}`,
/// `{"type":"runScript","path":"/Users/me/bin/deploy.sh"}`,
/// `{"type":"appCommand","button":"app.herdr.split-right"}` and `{"type":"steps","steps":[{"type":"wait","ms":300}]}`.
/// A missing `modifiers` list means no modifiers. A `text` must pass `BarAction.typeTextProblem`. A `typeText` may add
/// `"pressReturn":true`, which presses Return after the text; a missing key means false. A `path` is kept as
/// it is written, even when it is relative or empty: the script rule judges it when the button is drawn.
/// The steps of a `steps` action are read by `MacroStep` and must pass `MacroRule.stepsProblem`.
extension BarAction: Codable {
    /// The refusal for a button that uses the version 1 mode switch. Version 2 replaces it with switchGroup.
    static let switchModeReason = "a button uses switchMode, which version 2 replaces with switchGroup"

    private enum Keys: String, CodingKey {
        case type
        case keyCode
        case modifiers
        case key
        case url
        case group
        case text
        case pressReturn
        case path
        case button
        case steps
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "keystroke":
            self = try Self.decodeKeystroke(container)
        case "mediaKey":
            let name = try container.decode(String.self, forKey: .key)
            let key = try CodingHelpers.named(
                MediaKey.self, name, what: "media key", path: container.codingPath)
            self = .mediaKey(key)
        case "openURL":
            self = .openURL(try Self.decodeURL(container))
        case "switchGroup":
            self = .switchGroup(try Self.decodeGroup(container))
        case "typeText":
            self = try Self.decodeTypeText(container)
        case "runScript":
            self = .runScript(path: try container.decode(String.self, forKey: .path))
        case "appCommand":
            self = .appCommand(button: try Self.decodeAppButton(container))
        case "steps":
            self = .steps(try Self.decodeSteps(container))
        case "switchMode":
            throw Self.version1SwitchError(container.codingPath)
        default:
            let message = "unknown action type '\(ConfigDocument.echoed(type))'"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Keys.self)
        switch self {
        case .keystroke(let keyCode, let modifiers):
            try container.encode("keystroke", forKey: .type)
            try container.encode(keyCode, forKey: .keyCode)
            try container.encode(modifiers.map(\.rawValue).sorted(), forKey: .modifiers)
        case .mediaKey(let key):
            try container.encode("mediaKey", forKey: .type)
            try container.encode(key.rawValue, forKey: .key)
        case .openURL(let url):
            try container.encode("openURL", forKey: .type)
            try container.encode(url.absoluteString, forKey: .url)
        case .switchGroup(let target):
            try container.encode("switchGroup", forKey: .type)
            try container.encode(target.rawValue, forKey: .group)
        case .typeText(let text, let pressReturn):
            try container.encode("typeText", forKey: .type)
            try container.encode(text, forKey: .text)
            if pressReturn {
                try container.encode(true, forKey: .pressReturn)
            }
        case .runScript(let path):
            try container.encode("runScript", forKey: .type)
            try container.encode(path, forKey: .path)
        case .appCommand(let button):
            try container.encode("appCommand", forKey: .type)
            try container.encode(button, forKey: .button)
        case .steps(let steps):
            try container.encode("steps", forKey: .type)
            try container.encode(steps, forKey: .steps)
        }
    }

    private static func decodeKeystroke(_ container: KeyedDecodingContainer<Keys>) throws -> BarAction {
        let keys = try CodingHelpers.keystroke(container, keyCode: .keyCode, modifiers: .modifiers)
        return .keystroke(keyCode: keys.keyCode, modifiers: keys.modifiers)
    }

    /// The text of a `typeText` action. A missing `text` key fails like any other missing key, and a text
    /// that cannot be typed is refused with the reason `typeTextProblem` gives. A `pressReturn` key that is not
    /// a boolean is refused by the reader, and a missing one reads as false.
    private static func decodeTypeText(_ container: KeyedDecodingContainer<Keys>) throws -> BarAction {
        let text = try container.decode(String.self, forKey: .text)
        if let problem = BarAction.typeTextProblem(text) {
            throw CodingHelpers.corrupted(problem, path: container.codingPath)
        }
        let pressReturn = try container.decodeIfPresent(Bool.self, forKey: .pressReturn) ?? false
        return .typeText(text, pressReturn: pressReturn)
    }

    /// The steps of a `steps` action: each one is read as a `MacroStep`, and the list as a whole must pass
    /// `MacroRule.stepsProblem`, which holds the count and the total wait. The refusal names the rule only.
    private static func decodeSteps(_ container: KeyedDecodingContainer<Keys>) throws -> [MacroStep] {
        let steps = try container.decode([MacroStep].self, forKey: .steps)
        if let problem = MacroRule.stepsProblem(steps) {
            throw CodingHelpers.corrupted(problem, path: container.codingPath)
        }
        return steps
    }

    /// The button id of an `appCommand` action. An empty id names no button, so it is refused. Any other text is
    /// read as it was written, and a later check finds no command for an id that no preset holds.
    private static func decodeAppButton(_ container: KeyedDecodingContainer<Keys>) throws -> String {
        let button = try container.decode(String.self, forKey: .button)
        guard !button.isEmpty else {
            throw CodingHelpers.corrupted("an appCommand needs a button id", path: container.codingPath)
        }
        return button
    }

    /// The group that a `switchGroup` button shows. Its id must have the syntax of a group id. Whether the
    /// group is in the config is for `GroupTarget.resolve` to say.
    private static func decodeGroup(_ container: KeyedDecodingContainer<Keys>) throws -> GroupID {
        let name = try container.decode(String.self, forKey: .group)
        guard let group = GroupID(name) else {
            let message = "'\(ConfigDocument.echoed(name))' is not a valid group id"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
        return group
    }

    /// The error for a `switchMode` action, which version 2 refuses with `switchModeReason` as its text.
    private static func version1SwitchError(_ path: [CodingKey]) -> DecodingError {
        CodingHelpers.corrupted(switchModeReason, path: path)
    }

    /// Files that run when opened. `openURL` never opens them, so a config file cannot start a shell script.
    private static let scriptExtensions: Set<String> = ["command", "tool", "sh"]

    private static func decodeURL(_ container: KeyedDecodingContainer<Keys>) throws -> URL {
        let text = try container.decode(String.self, forKey: .url)
        guard !text.isEmpty, let url = URL(string: text) else {
            let message = "url is not a valid URL: '\(ConfigDocument.echoed(text))'"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
        guard !scriptExtensions.contains(url.pathExtension.lowercased()) else {
            let message = "openURL cannot open a script: '\(ConfigDocument.echoed(text))'"
            throw CodingHelpers.corrupted(message, path: container.codingPath)
        }
        return url
    }
}
