import Foundation

/// One step of a Run Steps draft: its kind, and the entry of each kind. Every entry stays while the sheet lives, so
/// a change of kind keeps what was typed. A step is made only from its own kind's entry, and its note says why that
/// entry cannot run.
public struct StepDraft: Equatable, Sendable {
    /// The kinds of step the editor offers, in the order of its pop-up.
    public enum Kind: CaseIterable, Equatable, Sendable {
        case pressKeys
        case typeText
        case openApp
        case openWebsite
        case wait
    }

    /// The kind of this step.
    public var kind: Kind
    /// The keys a Press Keys step presses, or nil until they are recorded.
    public var shortcut: ButtonShortcut?
    /// The text a Type Text step types, as typed.
    public var text: String
    /// The app an Open App step opens, or nil until one is chosen.
    public var appURL: URL?
    /// The address as typed for an Open Website step.
    public var websiteText: String
    /// The milliseconds a Wait step waits.
    public var milliseconds: Int

    /// A new step of `kind` with no entry chosen. A Wait step starts at the default wait.
    public init(kind: Kind = .pressKeys) {
        self.kind = kind
        self.shortcut = nil
        self.text = ""
        self.appURL = nil
        self.websiteText = ""
        self.milliseconds = MacroRule.defaultWaitMilliseconds
    }

    /// The draft of a stored step, so an edit opens with the step's own kind and entry. An app bundle opens as Open App
    /// and any other address as Open Website.
    public init(step: MacroStep) {
        self.init(kind: Self.kind(of: step))
        switch step {
        case .keystroke(let keyCode, let modifiers):
            shortcut = ButtonShortcut(keyCode: keyCode, modifiers: modifiers)
        case .typeText(let typed):
            text = typed
        case .openURL(let url):
            if MacroRule.opensAnApp(url) {
                appURL = url
            } else {
                websiteText = url.absoluteString
            }
        case .wait(let wait):
            milliseconds = wait
        }
    }

    /// The kind a stored step is drawn as.
    private static func kind(of step: MacroStep) -> Kind {
        switch step {
        case .keystroke:
            return .pressKeys
        case .typeText:
            return .typeText
        case .openURL(let url):
            return MacroRule.opensAnApp(url) ? .openApp : .openWebsite
        case .wait:
            return .wait
        }
    }

    /// The step this kind's entry makes, or nil while the entry is missing. A text or a wait is made even when it
    /// cannot run, so that `note` can say why.
    public var step: MacroStep? {
        switch kind {
        case .pressKeys:
            return shortcut.map { .keystroke(keyCode: $0.keyCode, modifiers: $0.modifiers) }
        case .typeText:
            return text.isEmpty ? nil : .typeText(text)
        case .openApp:
            return appURL.map { .openURL($0) }
        case .openWebsite:
            return websiteURL.map { .openURL($0) }
        case .wait:
            return .wait(milliseconds: milliseconds)
        }
    }

    /// The reason this step cannot run, in the words of its field. Nil when it can run, or when its entry is still
    /// missing, since a missing entry is not yet a wrong one.
    public var note: String? {
        switch kind {
        case .pressKeys:
            return nil
        case .typeText:
            return text.isEmpty ? nil : BarAction.typeTextProblem(text)
        case .openApp:
            return appURL.flatMap(MacroRule.stepURLProblem)
        case .openWebsite:
            return websiteNote
        case .wait:
            return MacroRule.waitProblem(milliseconds)
        }
    }

    /// The words that name the step in the steps list: "Press ⇧⌘P", "Type “Run tests”", "Open Safari",
    /// "Open github.com" or "Wait 0.3 s". A missing entry shows the name of its kind.
    public var summary: String {
        guard let made = step else { return Self.missingEntryName(of: kind) }
        return MacroWords.stepSummary(made)
    }

    /// The name of a kind whose entry is still missing, as the steps list shows it.
    private static func missingEntryName(of kind: Kind) -> String {
        switch kind {
        case .pressKeys:
            return "Press Keys"
        case .typeText:
            return "Type Text"
        case .openApp:
            return "Open App"
        case .openWebsite:
            return "Open Website"
        case .wait:
            return "Wait"
        }
    }

    /// The web address the step opens, or nil while the typed address is not one.
    private var websiteURL: URL? {
        ButtonWebAddress.url(from: websiteText)
    }

    /// The note of an Open Website step: the address note when something is typed that is not a web address.
    private var websiteNote: String? {
        let typed = websiteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty, websiteURL == nil else { return nil }
        return ButtonDraft.websiteNote
    }
}
