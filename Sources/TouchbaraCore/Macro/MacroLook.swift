import Foundation

/// The progress of a macro run that the bar shows: when the run started, on the clock the look is read with, and how
/// far it has got, from 0 to 1 (steps done over steps, or typed pieces over pieces).
public struct MacroRunProgress: Equatable, Sendable {
    /// When the run started, in seconds on the same clock as the look's `now`.
    public let startedAt: TimeInterval
    /// How far the run has got, from 0 to 1.
    public let fraction: Double

    /// The progress of a run that started at `startedAt` and has got `fraction` of the way.
    public init(startedAt: TimeInterval, fraction: Double) {
        self.startedAt = startedAt
        self.fraction = fraction
    }
}

/// Whether a macro may run: the digest the user approved, and the digest of the macro as it is now.
public struct MacroApproval: Equatable, Sendable {
    /// The digest stored when the user pressed OK, or nil when the user has not approved the macro.
    public let storedDigest: String?
    /// The digest of the macro as it is now.
    public let currentDigest: String

    /// The approval of a macro whose stored digest is `storedDigest`, compared with `currentDigest`.
    public init(storedDigest: String?, currentDigest: String) {
        self.storedDigest = storedDigest
        self.currentDigest = currentDigest
    }
}

/// The apps a macro button works in, the names of those apps, and the app in front.
public struct MacroApps: Equatable, Sendable {
    /// The bundle ids the button works in, in the order they were chosen. Empty means any app.
    public let worksIn: [String]
    /// The name of each bundle id. A bundle id with no name shows as itself.
    public let names: [String: String]
    /// The bundle id of the app in front, or nil when it is unknown.
    public let frontBundleID: String?

    /// The apps a button works in, with their names and the app in front.
    public init(worksIn: [String], names: [String: String], frontBundleID: String?) {
        self.worksIn = worksIn
        self.names = names
        self.frontBundleID = frontBundleID
    }
}

/// What a macro button draws and allows on the bar: whether a press may run, why it is dimmed, its tooltip, and its
/// running line. It is pure: the approval, the apps and the clock come in as values, so the look reads the same rules a
/// press reads, and no test waits for a clock.
public struct MacroLook: Equatable, Sendable {
    /// The shortest typed-text run, in seconds, that shows the running line. A quicker typed run shows no line. A Run
    /// Steps run shows its line from its first moment, so this delay does not apply to it.
    public static let lineDelay: TimeInterval = 0.5
    /// How long a refusal tooltip stays on the bar, in seconds.
    public static let refusalSeconds: TimeInterval = 3
    /// The tooltip of a press that finds another macro running.
    public static let busyTooltip = MacroWords.anotherMacroRunning

    /// True when a press may run the button.
    public let isEnabled: Bool
    /// The tooltip of the button, or nil for an action that is not a macro.
    public let tooltip: String?
    /// True when the running line shows under the icon.
    public let showsRunningLine: Bool
    /// The filled part of the running line, from 0 to 1.
    public let runningFraction: Double

    /// The look of `action` with its `approval`, the `apps` it works in, and the run in progress (`run`) read at the
    /// time `now`, on the same clock the run started with.
    public static func make(
        _ action: BarAction, approval: MacroApproval, apps: MacroApps, run: MacroRunProgress?,
        now: TimeInterval
    ) -> MacroLook {
        guard isMacro(action) else {
            return MacroLook(isEnabled: true, tooltip: nil, showsRunningLine: false, runningFraction: 0)
        }
        let approved = MacroApprovalRule.allowsRun(
            action, storedDigest: approval.storedDigest, currentDigest: approval.currentDigest)
        let inApp = AppPressRule.allows(targets: apps.worksIn, frontmost: apps.frontBundleID)
        let text = tooltip(for: action, approved: approved, inApp: inApp, apps: apps)
        return MacroLook(
            isEnabled: approved && inApp, tooltip: text,
            showsRunningLine: showsRunningLine(run, for: action, now: now),
            runningFraction: runningFraction(run))
    }

    /// True for the two actions a macro button runs: typed text and run steps.
    private static func isMacro(_ action: BarAction) -> Bool {
        switch action {
        case .typeText, .steps:
            return true
        case .keystroke, .mediaKey, .openURL, .switchGroup, .runScript, .appCommand:
            return false
        }
    }

    /// The tooltip: the approval sentence first, then the apps the button works in, then what the macro types or runs.
    private static func tooltip(
        for action: BarAction, approved: Bool, inApp: Bool, apps: MacroApps
    ) -> String? {
        if !approved {
            return MacroWords.notApproved
        }
        if !inApp {
            return MacroWords.worksOnly(in: apps.worksIn.map { apps.names[$0] ?? $0 })
        }
        switch action {
        case .typeText(let text, let pressReturn):
            return MacroWords.typedTooltip(text, pressReturn: pressReturn)
        case .steps(let steps):
            return MacroWords.stepsTooltip(steps)
        case .keystroke, .mediaKey, .openURL, .switchGroup, .runScript, .appCommand:
            return nil
        }
    }

    /// True when the running line shows. A Run Steps run shows it at once; a typed run shows it once it has lasted
    /// `lineDelay` seconds, so a quick typed run shows no line.
    private static func showsRunningLine(
        _ run: MacroRunProgress?, for action: BarAction, now: TimeInterval
    ) -> Bool {
        guard let run else { return false }
        switch action {
        case .steps:
            return true
        case .typeText:
            return now - run.startedAt >= lineDelay
        case .keystroke, .mediaKey, .openURL, .switchGroup, .runScript, .appCommand:
            return false
        }
    }

    /// The filled part of the running line: the run's fraction, kept between 0 and 1.
    private static func runningFraction(_ run: MacroRunProgress?) -> Double {
        guard let run else { return 0 }
        return min(max(run.fraction, 0), 1)
    }
}
