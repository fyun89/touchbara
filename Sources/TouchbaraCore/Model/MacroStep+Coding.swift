import Foundation

/// Readable JSON forms of a step, for example `{"type":"keystroke","keyCode":36,"modifiers":[]}`,
/// `{"type":"typeText","text":"Approve"}`, `{"type":"openURL","url":"https://github.com"}` and
/// `{"type":"wait","ms":300}`. A keystroke step has the keys of a keystroke button, and a missing `modifiers` list
/// means none. A missing `ms` reads as `MacroRule.defaultWaitMilliseconds`. Each value that breaks a rule of
/// `MacroRule` refuses the step, and a refusal names the rule without repeating any text.
extension MacroStep: Codable {
    private enum Keys: String, CodingKey {
        case type
        case keyCode
        case modifiers
        case text
        case url
        case milliseconds = "ms"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "keystroke":
            self = try Self.decodeKeystroke(container)
        case "typeText":
            self = try Self.decodeTypeText(container)
        case "openURL":
            self = .openURL(try Self.decodeURL(container))
        case "wait":
            self = try Self.decodeWait(container)
        default:
            let message = "unknown step type '\(ConfigDocument.echoed(type))'"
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
        case .typeText(let text):
            try container.encode("typeText", forKey: .type)
            try container.encode(text, forKey: .text)
        case .openURL(let url):
            try container.encode("openURL", forKey: .type)
            try container.encode(url.absoluteString, forKey: .url)
        case .wait(let milliseconds):
            try container.encode("wait", forKey: .type)
            try container.encode(milliseconds, forKey: .milliseconds)
        }
    }

    private static func decodeKeystroke(_ container: KeyedDecodingContainer<Keys>) throws -> MacroStep {
        let keys = try CodingHelpers.keystroke(container, keyCode: .keyCode, modifiers: .modifiers)
        return .keystroke(keyCode: keys.keyCode, modifiers: keys.modifiers)
    }

    /// The text of a typeText step, held to the typeText rule. The refusal does not repeat the text.
    private static func decodeTypeText(_ container: KeyedDecodingContainer<Keys>) throws -> MacroStep {
        let text = try container.decode(String.self, forKey: .text)
        if let problem = BarAction.typeTextProblem(text) {
            throw CodingHelpers.corrupted(problem, path: container.codingPath)
        }
        return .typeText(text)
    }

    /// The address of an openURL step, which must be an app bundle or a web address. The refusal does not repeat
    /// the address.
    private static func decodeURL(_ container: KeyedDecodingContainer<Keys>) throws -> URL {
        let text = try container.decode(String.self, forKey: .url)
        guard !text.isEmpty, let url = URL(string: text) else {
            throw CodingHelpers.corrupted("a step address is not a valid address", path: container.codingPath)
        }
        if let problem = MacroRule.stepURLProblem(url) {
            throw CodingHelpers.corrupted(problem, path: container.codingPath)
        }
        return url
    }

    /// The length of a wait step, in whole milliseconds, which reads the default when `ms` is absent.
    private static func decodeWait(_ container: KeyedDecodingContainer<Keys>) throws -> MacroStep {
        let stored = try container.decodeIfPresent(Int.self, forKey: .milliseconds)
        let milliseconds = stored ?? MacroRule.defaultWaitMilliseconds
        if let problem = MacroRule.waitProblem(milliseconds) {
            throw CodingHelpers.corrupted(problem, path: container.codingPath)
        }
        return .wait(milliseconds: milliseconds)
    }
}
