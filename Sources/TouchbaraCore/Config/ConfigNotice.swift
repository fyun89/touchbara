/// The problems the config notice reports: a warning, a file that cannot be used, a file from
/// a newer version, a save that failed, a save that went to a draft and an Apply that was refused.
/// Each reason is plain text with no folder path.
public enum ConfigIssue: Equatable, Sendable {
    /// A value that takes its default for this run, or a key kept as it was read.
    case warning(ConfigWarning)
    /// A file that is not used and is never changed. `reason` is the reader's plain reason.
    case unusable(reason: String)
    /// A file from a newer Touchbara, which is not used and is never changed.
    case newerVersion
    /// A save that could not be written. `reason` is the plain reason.
    case failedWrite(reason: String)
    /// An Apply that was refused because the file cannot be used. `reason` is the plain reason.
    case refusedApply(reason: String)
    /// A save that went to a draft beside the config file, because the file did not take it.
    /// `draftName` is the draft's file name.
    case savedToDraft(DraftReason, draftName: String)
    /// A file that is not used and is never changed, found by Edit Bar while the app runs. The run keeps
    /// the groups it started with, so the notice says that Edit Bar stays off instead. `reason` is the
    /// plain reason.
    case unusableWhileRunning(reason: String)
    /// A file from a newer Touchbara, found by Edit Bar while the app runs.
    case newerVersionWhileRunning
}

extension ConfigIssue {
    /// The issue for a file the reader refuses with `reason`. A file from a newer version has its own
    /// notice; any other refused file is unusable.
    public static func refusedFile(_ reason: String) -> ConfigIssue {
        reason == ConfigParser.newerVersionReason ? .newerVersion : .unusable(reason: reason)
    }

    /// The same problem, found by Edit Bar while the app runs. An unusable file and a newer file take
    /// their Edit Bar kinds; every other kind is unchanged.
    public var foundWhileRunning: ConfigIssue {
        switch self {
        case .unusable(let reason):
            return .unusableWhileRunning(reason: reason)
        case .newerVersion:
            return .newerVersionWhileRunning
        case .warning, .failedWrite, .refusedApply, .savedToDraft,
            .unusableWhileRunning, .newerVersionWhileRunning:
            return self
        }
    }
}

/// The text of one config notice: a fixed title, a body of one or two sentences that names the file, and a
/// key that tells one problem from another. Pure: the app's notifier posts it.
public struct ConfigNotice: Equatable, Sendable {
    public let title: String
    public let body: String
    /// The same for the same problem. A notice with a key already raised in this launch is not
    /// raised again (`ConfigNoticeLog`).
    public let key: String

    /// The title of every config notice.
    private static let noticeTitle = "Touchbara config problem"
    /// What a file problem found at launch says about the run.
    private static let notChanged = "Touchbara did not change it, and this run uses the defaults."
    /// What a file problem found while the app runs says: the file is not changed, and Edit Bar stays off.
    private static let editBarStaysOff =
        "Touchbara did not change it, and Edit Bar stays off until the file can be used."

    /// Builds the notice for `issue` in the file named `fileName`. Only the file name is given,
    /// never a folder path.
    public init(issue: ConfigIssue, fileName: String) {
        title = Self.noticeTitle
        body = Self.body(for: issue, fileName: fileName)
        key = Self.key(for: issue)
    }

    private static func body(for issue: ConfigIssue, fileName: String) -> String {
        switch issue {
        case .warning(let warning):
            return "In \(fileName), \(warning.message)"
        case .unusable(let reason):
            return "\(fileName) could not be used: \(sentence(reason)) \(notChanged)"
        case .newerVersion:
            return "\(fileName) is from a newer Touchbara. \(notChanged)"
        case .failedWrite(let reason):
            return "Touchbara could not save \(fileName): \(sentence(reason))"
        case .refusedApply(let reason):
            return
                "Touchbara did not apply your change to \(fileName): \(sentence(reason)) Nothing was written."
        case .savedToDraft(let reason, let draftName):
            return "Touchbara did not save your changes to \(fileName): \(draftReason(reason)). "
                + "They went to \(draftName)."
        case .unusableWhileRunning(let reason):
            return "\(fileName) could not be used: \(sentence(reason)) \(editBarStaysOff)"
        case .newerVersionWhileRunning:
            return "\(fileName) is from a newer Touchbara. \(editBarStaysOff)"
        }
    }

    /// Why a save went to a draft, in words that follow "did not save your changes to config.json: ".
    private static func draftReason(_ reason: DraftReason) -> String {
        switch reason {
        case .fileChanged:
            return "the file changed on disk after Edit Bar started"
        case .writeFailed:
            return "the file could not be written"
        case .readFailed:
            return "the file could not be read to check for changes"
        }
    }

    /// The reason with one full stop at its end, so a reason that already ends in one is not followed by a
    /// second.
    private static func sentence(_ reason: String) -> String {
        reason.hasSuffix(".") ? reason : reason + "."
    }

    /// The key of the problem. A warning is told apart by its field and message; a draft by its name; the
    /// other kinds by their reason.
    private static func key(for issue: ConfigIssue) -> String {
        switch issue {
        case .warning(let warning):
            return "warning|\(warning.field)|\(warning.message)"
        case .unusable(let reason):
            return "unusable|\(reason)"
        case .newerVersion:
            return "newerVersion"
        case .failedWrite(let reason):
            return "failedWrite|\(reason)"
        case .refusedApply(let reason):
            return "refusedApply|\(reason)"
        case .savedToDraft(_, let draftName):
            return "savedToDraft|\(draftName)"
        case .unusableWhileRunning(let reason):
            return "unusableWhileRunning|\(reason)"
        case .newerVersionWhileRunning:
            return "newerVersionWhileRunning"
        }
    }
}

/// Which config notices were raised in this launch. A notice raises once per key, so a menu
/// open or a timer never repeats it. Pure: it holds the keys it has raised and makes no system call.
public struct ConfigNoticeLog: Sendable {
    /// The keys of the notices raised so far in this launch.
    private var raised: Set<String> = []

    public init() {}

    /// True when `notice` should be raised now, and records that it was. False for a key already
    /// raised in this launch.
    public mutating func shouldRaise(_ notice: ConfigNotice) -> Bool {
        raised.insert(notice.key).inserted
    }
}
