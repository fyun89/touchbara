import Foundation

/// One line of the status menu's problem block, as data: what the line does, and the words it shows. The
/// app turns a clickable `Kind` into a menu command and a `.note` into a line that cannot be chosen.
public struct StatusProblemEntry: Equatable, Sendable {
    /// What a line does.
    public enum Kind: Equatable, Sendable {
        /// A row the user can click to open the Accessibility settings.
        case openAccessibility
        /// A row the user can click to open the Screen Recording settings.
        case openScreenRecording
        /// A line of text that cannot be chosen.
        case note
    }

    /// What the line does.
    public let kind: Kind
    /// The words the line shows.
    public let text: String

    /// Creates one line from its kind and its words.
    public init(kind: Kind, text: String) {
        self.kind = kind
        self.text = text
    }
}

/// What the status menu knows about the run: the two permissions, the config, the edit and the problems of
/// the run. Every part is optional, and an absent part adds no line.
public struct StatusProblemInput: Equatable, Sendable {
    /// Whether the Accessibility permission was granted.
    public var accessibilityGranted: Bool
    /// Whether the Screen Recording permission was granted.
    public var screenRecordingGranted: Bool
    /// The one-time note, shown as is: it already begins with "Config:".
    public var configNote: String?
    /// Why the config file could not be used.
    public var configProblem: String?
    /// The warnings of a usable config file, one line each, in the words of `ConfigWarning.message`.
    public var configWarnings: [String]
    /// The missing-target messages of the switch buttons, in the words of `SwitchTargets`.
    public var missingSwitchTargets: [String]
    /// The notice of the last edit, or nil when there is none.
    public var editNotice: String?
    /// How many items do not fit on the bar at its current width.
    public var droppedItems: Int
    /// The problems of the run, in the order they happened.
    public var problems: [String]

    /// Creates the input from its parts, with every optional part left out by default.
    public init(
        accessibilityGranted: Bool, screenRecordingGranted: Bool, configNote: String? = nil,
        configProblem: String? = nil, configWarnings: [String] = [], missingSwitchTargets: [String] = [],
        editNotice: String? = nil, droppedItems: Int = 0, problems: [String] = []
    ) {
        self.accessibilityGranted = accessibilityGranted
        self.screenRecordingGranted = screenRecordingGranted
        self.configNote = configNote
        self.configProblem = configProblem
        self.configWarnings = configWarnings
        self.missingSwitchTargets = missingSwitchTargets
        self.editNotice = editNotice
        self.droppedItems = droppedItems
        self.problems = problems
    }
}

/// The lines of the status menu's problem block, in order. When every part is fine the list is empty, so
/// the menu shows no empty problem block and no empty separator.
public enum StatusProblemEntries {
    /// The words of the accessibility row, which opens the settings that grant it. The builder's warning line splits
    /// the same words around its link, and a test holds the two together.
    static let accessibilityText = "Accessibility is missing: Open Settings"
    /// The words of the screen recording row, which opens the settings that grant it.
    private static let screenRecordingText = "Screen Recording is missing: Open Settings"

    /// The problem lines of `input`, in order: the two permissions, the config note, the config problem,
    /// the config warnings, the missing switch targets, the edit notice, the dropped items and the problems
    /// of the run.
    public static func make(_ input: StatusProblemInput) -> [StatusProblemEntry] {
        var entries: [StatusProblemEntry] = []
        if !input.accessibilityGranted {
            entries.append(StatusProblemEntry(kind: .openAccessibility, text: Self.accessibilityText))
        }
        if !input.screenRecordingGranted {
            entries.append(StatusProblemEntry(kind: .openScreenRecording, text: Self.screenRecordingText))
        }
        if let configNote = input.configNote {
            entries.append(note(configNote))
        }
        if let configProblem = input.configProblem {
            entries.append(note("Config: \(configProblem)"))
        }
        for warning in input.configWarnings {
            entries.append(note("Config: \(warning)"))
        }
        for message in input.missingSwitchTargets {
            entries.append(note("Config: \(message)"))
        }
        if let editNotice = input.editNotice {
            entries.append(note("Edit: \(editNotice)"))
        }
        if let dropped = droppedItemsText(input.droppedItems) {
            entries.append(note(dropped))
        }
        for problem in input.problems {
            entries.append(note("Problem: \(problem)"))
        }
        return entries
    }

    /// "1 item does not fit on the bar" for 1, "<n> items do not fit on the bar" for 2 or more; nil for 0
    /// or less.
    public static func droppedItemsText(_ count: Int) -> String? {
        guard count > 0 else { return nil }
        return count == 1 ? "1 item does not fit on the bar" : "\(count) items do not fit on the bar"
    }

    /// One line of text that cannot be chosen.
    private static func note(_ text: String) -> StatusProblemEntry {
        StatusProblemEntry(kind: .note, text: text)
    }
}
