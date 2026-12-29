import Foundation

/// The limits of a Run Steps button in one place: the number of steps, the wait of one Wait step, the waiting of a
/// whole run, and the addresses a step may open. The file reader, the builder and the runner ask these rules, so a
/// value that one accepts is accepted by all of them. Every rule is pure, and a refusal names the rule only, never
/// a text.
public enum MacroRule {
    /// The fewest and the most steps a Run Steps button may hold.
    public static let stepCountRange: ClosedRange<Int> = 1...20
    /// The shortest and the longest wait of one Wait step, in milliseconds.
    public static let waitRange: ClosedRange<Int> = 100...5_000
    /// The wait of a Wait step that has no `ms` key, in milliseconds (0.3 seconds).
    public static let defaultWaitMilliseconds = 300
    /// The most milliseconds one run may wait in all, counting its Wait steps together (30 seconds).
    public static let totalWaitLimit = 30_000

    /// Why `steps` cannot be run, in one short plain sentence, or nil when they can. The count is checked first,
    /// then each step, then the total wait, so the first rule that the list breaks is the one named.
    public static func stepsProblem(_ steps: [MacroStep]) -> String? {
        guard stepCountRange.contains(steps.count) else {
            return
                "a Run Steps button holds \(stepCountRange.lowerBound) to \(stepCountRange.upperBound) steps"
        }
        if let problem = steps.lazy.compactMap(problem(for:)).first {
            return problem
        }
        let totalWait = steps.reduce(0) { $0 + waitMilliseconds(of: $1) }
        guard totalWait <= totalWaitLimit else {
            return "the Wait steps add up to more than \(totalWaitLimit) milliseconds"
        }
        return nil
    }

    /// Why one step cannot be run, or nil when it can. A text follows `BarAction.typeTextProblem`, an address
    /// follows `stepURLProblem` and a wait follows `waitProblem`. A keystroke is always valid, since its key code
    /// already fits 16 bits when it is read.
    public static func problem(for step: MacroStep) -> String? {
        switch step {
        case .keystroke:
            return nil
        case .typeText(let text):
            return BarAction.typeTextProblem(text)
        case .openURL(let url):
            return stepURLProblem(url)
        case .wait(let milliseconds):
            return waitProblem(milliseconds)
        }
    }

    /// True when the URL opens an app: a file whose name ends in .app in any case, with at least one character before
    /// it. A web address never opens an app, whatever its name ends in.
    public static func opensAnApp(_ url: URL) -> Bool {
        url.isFileURL && AppBundleName.isBundleName(url.lastPathComponent)
    }

    /// Why a step may not open `url`, or nil when it may. A step opens an app bundle, which is a file URL whose
    /// name ends in .app in any case, or a web address with the http or https scheme. It opens nothing else: no
    /// script, no other scheme and no document.
    public static func stepURLProblem(_ url: URL) -> String? {
        if opensAnApp(url) {
            return nil
        }
        if ButtonEditability.isWebAddress(url) {
            return nil
        }
        return "a step opens an app or a web address that starts with http or https, and nothing else"
    }

    /// Why a Wait step of `milliseconds` is refused, or nil when the wait is in range.
    public static func waitProblem(_ milliseconds: Int) -> String? {
        guard waitRange.contains(milliseconds) else {
            return "a Wait step holds \(waitRange.lowerBound) to \(waitRange.upperBound) milliseconds"
        }
        return nil
    }

    /// The milliseconds a step waits: its own for a Wait step, and none for every other step.
    private static func waitMilliseconds(of step: MacroStep) -> Int {
        guard case .wait(let milliseconds) = step else { return 0 }
        return milliseconds
    }
}
