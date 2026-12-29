import Testing

@testable import TouchbaraCore

/// The words of the four launch alerts about an old config file, compared word for word.
@Suite("The words of the launch alerts")
struct StartupAlertContentTests {
    /// The sentence that says the session goes on with the new settings only.
    static let session = "Continue uses the new settings for this session only."
    /// The sentence that says the old file is untouched and cannot be saved to.
    static let stays = "The old file stays as it is, and bar changes cannot be saved until it is fixed."

    /// Input: `oldFileFound()`. Expected: an informational alert with the title "Found settings from an
    /// older version.", that body, and the two buttons with "Keep a backup and continue" first. Why: the
    /// alert says what happens next and offers the safe answer first, so Return keeps the backup.
    @Test("the old file alert is informational and offers to keep a backup first")
    func oldFileFoundWords() {
        let alert = StartupAlerts.oldFileFound()
        #expect(alert.style == .informational)
        #expect(alert.title == "Found settings from an older version.")
        #expect(alert.body == "This version cannot read them. A backup of the old file is kept beside it.")
        #expect(alert.buttons == ["Keep a backup and continue", "Quit and fix it myself"])
        #expect(alert.buttons.first == "Keep a backup and continue")
    }

    /// Input: `backupFailed(reason: "the new file could not be written")`. Expected: a warning alert whose
    /// body is the reason, one full stop, a newline, then the sentence about the session and the one about
    /// the old file. Why: the alert says why the set-aside failed and what going on costs, without
    /// touching the old file.
    @Test("the backup failed alert names the reason and then what going on costs")
    func backupFailedWords() {
        let alert = StartupAlerts.backupFailed(reason: "the new file could not be written")
        #expect(alert.style == .warning)
        #expect(alert.title == "Could not back up your old settings.")
        #expect(alert.body == "the new file could not be written.\n" + Self.session + " " + Self.stays)
        #expect(
            alert.buttons == ["Continue with new settings", "Replace the old file", "Quit and fix it myself"])
        #expect(alert.buttons.first == "Continue with new settings")
    }

    /// Input: `oldSettingsKept(reason: "the folder is read only", backupName: "config.v1.json.bak")`.
    /// Expected: a warning alert with the reason, the file name the old settings are kept at, and the
    /// sentence about the session. Why: it names the backup, so the user knows where the old settings are
    /// before choosing.
    @Test("the kept settings alert names the reason and the backup file")
    func oldSettingsKeptWords() {
        let alert = StartupAlerts.oldSettingsKept(
            reason: "the folder is read only", backupName: "config.v1.json.bak")
        #expect(alert.style == .warning)
        #expect(alert.title == "Could not put your old settings file back.")
        #expect(
            alert.body == "the folder is read only. Your old settings are kept as config.v1.json.bak.\n"
                + Self.session)
        #expect(alert.buttons == ["Continue with new settings", "Quit and fix it myself"])
        #expect(alert.buttons.first == "Continue with new settings")
    }

    /// Input: `confirmReplace()`. Expected: a critical alert titled "Replace the old settings file?" with
    /// the body about the loss and the buttons "Cancel" and "Replace". Why: this is the only step that loses
    /// data, so it is loud and its first button is the one that changes nothing.
    @Test("the replace question is critical and puts Cancel first")
    func confirmReplaceWords() {
        let alert = StartupAlerts.confirmReplace()
        #expect(alert.style == .critical)
        #expect(alert.title == "Replace the old settings file?")
        #expect(alert.body == "Your old settings will be lost. This cannot be undone.")
        #expect(alert.buttons == ["Cancel", "Replace"])
        #expect(alert.buttons.first == "Cancel")
    }

    /// Input: the reason "disk full.:". Expected: the body of the backup-failed alert begins "disk full."
    /// with one full stop and no doubled punctuation. Why: the app trims the punctuation of a reason the
    /// same way, so an alert never reads "disk full..".
    @Test("a reason that ends in a full stop and a colon is trimmed to one full stop")
    func reasonPunctuationIsTrimmed() {
        let alert = StartupAlerts.backupFailed(reason: "disk full.:")
        #expect(alert.body.hasPrefix("disk full.\n" + Self.session))
        #expect(!alert.body.contains(".."))
        #expect(!alert.body.contains(":."))
    }

    /// Input: an empty reason for `backupFailed`. Expected: a body with no reason sentence, only the two
    /// sentences. Why: an empty reason would leave ". " at the front of the body, which reads as a broken
    /// sentence.
    @Test("an empty reason leaves the reason sentence out of the backup failed alert")
    func emptyReasonHasNoSentenceInBackupFailed() {
        #expect(StartupAlerts.backupFailed(reason: "").body == Self.session + " " + Self.stays)
    }

    /// Input: a reason of two spaces for `oldSettingsKept`. Expected: a body that starts with "Your old
    /// settings are kept as ...", with no leading punctuation. Why: the same rule as the backup-failed
    /// alert, so neither alert starts with a full stop.
    @Test("an empty reason leaves the reason sentence out of the kept settings alert")
    func emptyReasonHasNoSentenceInKeptSettings() {
        let alert = StartupAlerts.oldSettingsKept(reason: "  ", backupName: "config.v1.json.bak")
        #expect(alert.body == "Your old settings are kept as config.v1.json.bak.\n" + Self.session)
    }

    /// Input: a plain reason and the file name "config.v1.json.bak" in all four alerts. Expected: no "/"
    /// anywhere in a title, a body or a button. Why: an alert names the file, not its path, so the words
    /// never show where the config lives.
    @Test("no alert text holds a path separator")
    func noTextHoldsAPathSeparator() {
        let alerts = [
            StartupAlerts.oldFileFound(), StartupAlerts.backupFailed(reason: "the disk is full"),
            StartupAlerts.oldSettingsKept(reason: "the disk is full", backupName: "config.v1.json.bak"),
            StartupAlerts.confirmReplace()
        ]
        let texts = alerts.flatMap { [$0.title, $0.body] + $0.buttons }
        #expect(texts.allSatisfy { !$0.contains("/") })
    }
}
