import Foundation
import Testing

@testable import TouchbaraCore

/// The config notice text: a fixed title, one or two plain sentences that name the
/// file, no folder path and no dash.
@Suite("Config notice text")
struct ConfigNoticeTests {
    /// The warning for a bad height, as the reader words it.
    static let heightWarning = ConfigWarning(
        field: "bar.height", message: "bar.height 'tall' is not a number. This run uses 40.")

    /// One issue of each kind, for the tests that apply to every kind.
    static let everyIssue: [ConfigIssue] = [
        .warning(heightWarning),
        .unusable(reason: "missing version"),
        .newerVersion,
        .failedWrite(reason: "the disk is full"),
        .refusedApply(reason: "the file cannot be used"),
        .savedToDraft(.writeFailed, draftName: "config.draft.json")
    ]

    /// Input: each kind of issue. Expected: every notice has the fixed title. Why: every config
    /// notice has the same title.
    @Test("every notice has the title Touchbara config problem")
    func titleIsFixed() {
        for issue in Self.everyIssue {
            let notice = ConfigNotice(issue: issue, fileName: "config.json")
            #expect(notice.title == "Touchbara config problem", "\(issue)")
        }
    }

    /// Input: a bad height warning in config.json. Expected: the body names the file and the value,
    /// in two sentences. Why: the notice says which value is wrong and where it is.
    @Test("a warning names the file and the value")
    func warningBody() {
        let notice = ConfigNotice(issue: .warning(Self.heightWarning), fileName: "config.json")
        let expected = "In config.json, bar.height 'tall' is not a number. This run uses 40."
        #expect(notice.body == expected)
    }

    /// Input: a file that cannot be used, for the reason "missing version". Expected: the body
    /// gives the reason, and says that the file was not changed and that this run uses the
    /// defaults. Why: the user needs to know the file is safe and what the app is doing.
    @Test("an unusable file gives its reason and says it was not changed")
    func unusableBody() {
        let issue = ConfigIssue.unusable(reason: "missing version")
        let notice = ConfigNotice(issue: issue, fileName: "config.json")
        let expected =
            "config.json could not be used: missing version. "
            + "Touchbara did not change it, and this run uses the defaults."
        #expect(notice.body == expected)
    }

    /// Input: an unusable file whose reason already ends with a full stop. Expected: the body has
    /// no double full stop. Why: the reader's reasons are sentences, and the notice adds its own.
    @Test("a reason that already ends with a full stop is not followed by a second one")
    func reasonFullStopIsNotDoubled() {
        let issue = ConfigIssue.unusable(reason: "The file is not a JSON object.")
        let body = ConfigNotice(issue: issue, fileName: "config.json").body
        #expect(!body.contains(".."))
        #expect(body.contains("The file is not a JSON object. Touchbara did not change it"))
    }

    /// Input: a file from a newer version. Expected: the body says that the file is from a newer
    /// Touchbara and was not changed. Why: the user must know that the file was left alone for a
    /// newer version.
    @Test("a newer file says so and that it was not changed")
    func newerBody() {
        let notice = ConfigNotice(issue: .newerVersion, fileName: "config.json")
        let expected =
            "config.json is from a newer Touchbara. "
            + "Touchbara did not change it, and this run uses the defaults."
        #expect(notice.body == expected)
    }

    /// Input: a save that could not be written, and an Apply that was refused. Expected: each body
    /// names the file and gives the reason. Why: the user learns that nothing was saved, and why.
    @Test("a failed save and a refused Apply each name the file and the reason")
    func saveAndApplyBodies() {
        let failed = ConfigIssue.failedWrite(reason: "the disk is full")
        let saved = ConfigNotice(issue: failed, fileName: "config.json").body
        #expect(saved == "Touchbara could not save config.json: the disk is full.")
        let refused = ConfigIssue.refusedApply(reason: "the file cannot be used")
        let applied = ConfigNotice(issue: refused, fileName: "config.json").body
        let expected =
            "Touchbara did not apply your change to config.json: "
            + "the file cannot be used. Nothing was written."
        #expect(applied == expected)
    }

    /// Input: a save that went to `config.draft.json`, once for each reason a draft is written. Expected:
    /// each body names the file and the draft, and says why the save was refused. Why: the user must find
    /// the changes, and must know that config.json did not take them.
    @Test("a save that went to a draft names the reason and the draft")
    func draftBodies() {
        let reasons: [(DraftReason, String)] = [
            (.fileChanged, "the file changed on disk after Edit Bar started"),
            (.writeFailed, "the file could not be written"),
            (.readFailed, "the file could not be read to check for changes")
        ]
        for (reason, text) in reasons {
            let issue = ConfigIssue.savedToDraft(reason, draftName: "config.draft.json")
            let body = ConfigNotice(issue: issue, fileName: "config.json").body
            let expected =
                "Touchbara did not save your changes to config.json: \(text). "
                + "They went to config.draft.json."
            #expect(body == expected, "\(reason)")
        }
    }

    /// Input: two drafts, `config.draft.json` and `config.draft-2.json`, from two refused saves. Expected:
    /// each draft has its own key, so the second refused save raises its own notice. Why: a new draft is
    /// new information the user needs.
    @Test("each draft has its own key, so a second refused save raises its own notice")
    func draftKeysFollowTheDraftName() {
        let first = ConfigNotice(
            issue: .savedToDraft(.fileChanged, draftName: "config.draft.json"), fileName: "config.json")
        let second = ConfigNotice(
            issue: .savedToDraft(.fileChanged, draftName: "config.draft-2.json"), fileName: "config.json")
        #expect(first.key != second.key)
    }

    /// Input: each kind of issue. Expected: each body is not empty, names the file, has one or two
    /// sentences, and has no em dash, no en dash and no folder path. Why: these rules hold for
    /// every notice that can reach the user.
    @Test("every kind of notice names the file, has one or two sentences, and has no dash or path")
    func everyBodyFollowsTheRules() {
        for issue in Self.everyIssue {
            let body = ConfigNotice(issue: issue, fileName: "config.json").body
            #expect(body.contains("config.json"), "\(issue)")
            let sentences = sentenceCount(body)
            #expect((1...2).contains(sentences), "\(issue) has \(sentences) sentences")
            #expect(!body.contains("\u{2014}"), "\(issue)")
            #expect(!body.contains("\u{2013}"), "\(issue)")
            #expect(!body.contains("/"), "\(issue)")
        }
    }

    /// Input: a newer file, named `backup.json` when it is given that name. Expected: the body
    /// names that file and not config.json. Why: the notice names the file it is given, so a backup
    /// is never mistaken for the config file.
    @Test("the body names the file it is given")
    func bodyNamesTheGivenFile() {
        let notice = ConfigNotice(issue: .newerVersion, fileName: "backup.json")
        #expect(notice.body.hasPrefix("backup.json is from a newer Touchbara."))
        #expect(!notice.body.contains("config.json"))
    }

    /// Input: the same warning twice, a different warning on the same field, and an unusable file.
    /// Expected: the same problem has the same key, and each different problem has a different
    /// key. Why: the key decides which problem a notice repeats for.
    @Test("the same problem has the same key, and a different problem has a different key")
    func keysTellProblemsApart() {
        let first = ConfigNotice(issue: .warning(Self.heightWarning), fileName: "config.json")
        let again = ConfigNotice(issue: .warning(Self.heightWarning), fileName: "config.json")
        let other = ConfigWarning(
            field: "bar.height", message: "bar.height 'short' is not a number. This run uses 40.")
        let changed = ConfigNotice(issue: .warning(other), fileName: "config.json")
        let unusable = ConfigNotice(issue: .unusable(reason: "missing version"), fileName: "config.json")
        #expect(first.key == again.key)
        #expect(first.key != changed.key)
        #expect(first.key != unusable.key)
    }

    /// Input: an unusable file that Edit Bar finds while the app runs, for the reason "unknown item type
    /// 'gizmo'". Expected: the body gives the reason, says the file was not changed, and says that Edit Bar
    /// stays off until the file can be used. Why: the run keeps the groups it started with, so the launch
    /// sentence "this run uses the defaults" would be false here.
    @Test("an unusable file that Edit Bar finds says Edit Bar stays off, not that the run uses the defaults")
    func editBarUnusableBody() {
        let issue = ConfigIssue.unusableWhileRunning(reason: "unknown item type 'gizmo'")
        let body = ConfigNotice(issue: issue, fileName: "config.json").body
        let expected =
            "config.json could not be used: unknown item type 'gizmo'. "
            + "Touchbara did not change it, and Edit Bar stays off until the file can be used."
        #expect(body == expected)
    }

    /// Input: a file from a newer version that Edit Bar finds while the app runs. Expected: the body says
    /// the file is from a newer Touchbara, that it was not changed, and that Edit Bar stays off until the
    /// file can be used. Why: the launch sentence would otherwise be false for this notice too.
    @Test("a newer file that Edit Bar finds says Edit Bar stays off, not that the run uses the defaults")
    func editBarNewerBody() {
        let body = ConfigNotice(issue: .newerVersionWhileRunning, fileName: "config.json").body
        let expected =
            "config.json is from a newer Touchbara. "
            + "Touchbara did not change it, and Edit Bar stays off until the file can be used."
        #expect(body == expected)
    }

    /// Input: an unusable file read at launch, and the same file found while the app runs. Expected: the
    /// Edit Bar issue is a different kind with its own key, so the launch notice does not hide it. Why: each
    /// notice must say what the app does at that moment.
    @Test("a file found while running has its own key, so the launch notice does not hide it")
    func whileRunningHasItsOwnKey() {
        let launch = ConfigIssue.unusable(reason: "missing version")
        let running = launch.foundWhileRunning
        #expect(running == .unusableWhileRunning(reason: "missing version"))
        let launchKey = ConfigNotice(issue: launch, fileName: "config.json").key
        let runningKey = ConfigNotice(issue: running, fileName: "config.json").key
        #expect(launchKey != runningKey)
    }

    /// Input: each kind of issue, passed through `foundWhileRunning`. Expected: an unusable file and a newer
    /// file become their Edit Bar kinds, and every other kind stays as it is. Why: only the two kinds that
    /// claimed the run uses the defaults need the Edit Bar wording.
    @Test("only an unusable or newer file changes when Edit Bar finds it")
    func foundWhileRunningChangesOnlyTwoKinds() {
        let unchanged: [ConfigIssue] = [
            .warning(Self.heightWarning),
            .failedWrite(reason: "the disk is full"),
            .refusedApply(reason: "the file cannot be used"),
            .savedToDraft(.writeFailed, draftName: "config.draft.json"),
            .unusableWhileRunning(reason: "missing version"),
            .newerVersionWhileRunning
        ]
        for issue in unchanged {
            #expect(issue.foundWhileRunning == issue, "\(issue)")
        }
        let unusable = ConfigIssue.unusable(reason: "missing version").foundWhileRunning
        #expect(unusable == .unusableWhileRunning(reason: "missing version"))
        #expect(ConfigIssue.newerVersion.foundWhileRunning == .newerVersionWhileRunning)
    }

    /// Input: each Edit Bar kind of issue. Expected: each body names the file, has one or two sentences,
    /// and has no em dash and no en dash. Why: the rules that hold for every notice hold for the new
    /// wording too.
    @Test("every Edit Bar notice names the file, has one or two sentences, and has no dash")
    func everyEditBarBodyFollowsTheRules() {
        let issues: [ConfigIssue] = [
            .unusableWhileRunning(reason: "unknown item type 'gizmo'"),
            .newerVersionWhileRunning
        ]
        for issue in issues {
            let body = ConfigNotice(issue: issue, fileName: "config.json").body
            #expect(body.contains("config.json"), "\(issue)")
            #expect((1...2).contains(sentenceCount(body)), "\(issue)")
            #expect(!body.contains("\u{2014}"), "\(issue)")
            #expect(!body.contains("\u{2013}"), "\(issue)")
        }
    }

    /// The number of sentences in `text`: each full stop that ends the text or is followed by a
    /// space ends one. A full stop inside a word, such as in `config.json`, does not count.
    private func sentenceCount(_ text: String) -> Int {
        let characters = Array(text)
        return characters.indices.filter { index in
            characters[index] == "." && (index + 1 == characters.count || characters[index + 1] == " ")
        }.count
    }
}
