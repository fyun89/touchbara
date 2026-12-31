import Testing

@testable import TouchbaraCore

/// The rules Core decides for the updater: whether a build can update at all, which test feed a build may use,
/// when the updater starts and checks, what a found update means for the session, and the words the app shows.
/// Every test compares whole values, so a change to a rule or a word shows up here first.
@Suite("Update rules")
struct UpdateRulesTests {
    /// The dash that the house rules keep out of the code, the comments and every word of the app.
    static let emDash: Character = "\u{2014}"

    /// The appcast of this repository's first updater release, the feed address that a release build is given.
    static let releaseFeed = "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml"

    /// Input: a feed address and a public key that are both filled in, as the Info.plist of a release build holds
    /// them. Expected: `.release`. Why: only a build with both release inputs may check for updates. The feed says
    /// where to look, and the key says which update may be installed.
    @Test("a feed address and a public key together make a release build")
    func releaseWhenBothInputsAreFilled() {
        #expect(UpdateAvailability.of(feedURL: Self.releaseFeed, publicKey: "public-key") == .release)
    }

    /// Input: no feed address, or no public key, with the other input filled in. Expected: `.sourceBuild` in each
    /// case. Why: a source build carries no release feed or key, so it must never start the updater or check.
    @Test("a missing feed address or public key makes a source build")
    func sourceBuildWhenAnInputIsMissing() {
        #expect(UpdateAvailability.of(feedURL: nil, publicKey: "public-key") == .sourceBuild)
        #expect(UpdateAvailability.of(feedURL: Self.releaseFeed, publicKey: nil) == .sourceBuild)
        #expect(UpdateAvailability.of(feedURL: nil, publicKey: nil) == .sourceBuild)
    }

    /// Input: an empty value, spaces only, or spaces, tabs and line breaks only, in either input while the other
    /// input is filled in. Expected: `.sourceBuild`. Why: a blank value in the plist is no address and no key, so a
    /// blank must never start the updater.
    @Test("a blank feed address or public key makes a source build", arguments: ["", "   ", " \t\n "])
    func sourceBuildWhenAnInputIsBlank(_ blank: String) {
        #expect(UpdateAvailability.of(feedURL: blank, publicKey: "public-key") == .sourceBuild)
        #expect(UpdateAvailability.of(feedURL: Self.releaseFeed, publicKey: blank) == .sourceBuild)
    }

    /// Input: the appcast of a tagged release of this repository, as given and with the scheme and host in capitals.
    /// Expected: the same string back, unchanged. Why: these are the feed addresses a test feed may name, and Sparkle
    /// must receive them exactly as given.
    @Test(
        "this repository's appcast is accepted unchanged",
        arguments: [
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "HTTPS://GITHUB.COM/fyun89/touchbara/releases/download/v0.2.0/appcast.xml"
        ])
    func acceptsThisRepositoryAppcast(_ value: String) {
        #expect(UpdateTestFeed.accepted(value) == value)
    }

    /// Input: nil, meaning the defaults key is not set. Expected: nil. Why: nil means Sparkle uses the feed the build
    /// was made with, which is what every user gets.
    @Test("no test feed is set, so nil is given")
    func refusesNil() {
        #expect(UpdateTestFeed.accepted(nil) == nil)
    }

    /// Input: a value that is empty, only spaces, or not an address at all. Expected: nil. Why: with no usable test
    /// feed Sparkle keeps the feed the build was made with, so a stray value must never replace it.
    @Test(
        "a blank value or a value that is not an address gives no test feed",
        arguments: [
            "", "   ", "not a web address"
        ])
    func refusesBlankOrNonAddress(_ value: String) {
        #expect(UpdateTestFeed.accepted(value) == nil)
    }

    /// Input: one address outside the rule: another scheme, host, owner or repository, a user name, a password, a
    /// port, a query, an empty query, a fragment, an empty fragment, a dot segment written as `..` or `%2e%2e`, an
    /// encoded slash that brings in a dot segment or an extra segment, an empty segment, a trailing slash, another
    /// file name, no file name at all, a path that is not a download of a tagged release (the latest release, a blob,
    /// a raw file, a tag page, the repository root), or a download with no tag, an empty tag, a dot tag or an extra
    /// segment. Expected: nil for each. Why: a test feed may name only the appcast of one tagged release of this
    /// repository, so a value cannot aim the updater at another server, another file or a file outside the releases.
    @Test(
        "an address outside this repository's https appcast gives no test feed",
        arguments: [
            "http://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://example.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://api.github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://github.com.example.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://github.com/fyun89/other/releases/download/v0.2.0/appcast.xml",
            "https://github.com/someone/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://user@github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://user:secret@github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://github.com:8443/fyun89/touchbara/releases/download/v0.2.0/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml?beta=1",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml?",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml#notes",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml#",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/../appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/%2e%2e/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0%2F..%2Fappcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0//appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml/",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/appcast.xml.bak",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/latest.yml",
            "https://github.com/fyun89/touchbara/releases/latest/download/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/tag/v0.2.0/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download//appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/./appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0/extra/appcast.xml",
            "https://github.com/fyun89/touchbara/releases/download/v0.2.0%2Fextra/appcast.xml",
            "https://github.com/fyun89/touchbara/blob/main/appcast.xml",
            "https://github.com/fyun89/touchbara/raw/refs/pull/1/head/appcast.xml",
            "https://github.com/fyun89/touchbara/appcast.xml",
            "https://github.com/fyun89/touchbara"
        ])
    func refusesOtherAddresses(_ value: String) {
        #expect(UpdateTestFeed.accepted(value) == nil)
    }

    /// Input: a source build, with the daily check on, then off. Expected: nothing starts and no check runs, in both
    /// cases. Why: a source build has no Sparkle at all, so nothing may start or check, whatever the setting says.
    @Test("a source build starts nothing and checks nothing")
    func sourceBuildPlanStartsNothing() {
        let withDailyCheck = UpdateStartPlan.of(availability: .sourceBuild, automaticChecks: true)
        let withoutDailyCheck = UpdateStartPlan.of(availability: .sourceBuild, automaticChecks: false)
        #expect(withDailyCheck == UpdateStartPlan(startsUpdater: false, checksNow: false))
        #expect(withoutDailyCheck == UpdateStartPlan(startsUpdater: false, checksNow: false))
    }

    /// Input: a release build with the daily check on, then off. Expected: the updater starts in both cases, and a
    /// check runs at once only with the daily check on. Why: the updater always starts, so the manual check works,
    /// while the check at launch follows the daily-check setting.
    @Test("a release build starts the updater and checks at once only with the daily check on")
    func releasePlanChecksAtOnceOnlyWhenAutomatic() {
        let withDailyCheck = UpdateStartPlan.of(availability: .release, automaticChecks: true)
        let withoutDailyCheck = UpdateStartPlan.of(availability: .release, automaticChecks: false)
        #expect(withDailyCheck == UpdateStartPlan(startsUpdater: true, checksNow: true))
        #expect(withoutDailyCheck == UpdateStartPlan(startsUpdater: true, checksNow: false))
    }

    /// Input: a new session that has shown nothing yet. Expected: no update found. Why: the status menu offers an
    /// update only once the session has shown one.
    @Test("a new session has no update found")
    func newSessionFindsNothing() {
        let session = UpdateSession()
        #expect(session.updateFound == false)
    }

    /// Input: a session that shows a found update. Expected: an update found. Why: the status menu offers the update
    /// from the moment the session shows it, whether the daily check or a manual check found it.
    @Test("showing an update marks it as found")
    func willShowMarksFound() {
        var session = UpdateSession()
        session.willShow()
        #expect(session.updateFound)
    }

    /// Input: a session that showed an update and then finished. Expected: no update found. Why: the menu stops
    /// offering the update when its session ends, and a later check offers it again only when it finds it again.
    @Test("finishing the session clears the found update")
    func didFinishClearsFound() {
        var session = UpdateSession()
        session.willShow()
        session.didFinish()
        #expect(session.updateFound == false)
    }

    /// Input: the four updater words as the app shows them. Expected: exactly the approved strings, with each ellipsis
    /// written as the single ellipsis character. Why: the wording was approved word for word, so any change must show
    /// here first.
    @Test("the four updater words are the approved strings")
    func approvedWords() {
        #expect(UpdateWords.checkTitle == "Check for Updates…")
        #expect(UpdateWords.automaticTitle == "Enable Automatic Check")
        #expect(
            UpdateWords.sourceBuildCaption == "This copy was built from source and does not update itself.")
        #expect(UpdateWords.menuTitle == "Update Available…")
    }

    /// Input: the spoken label of the check button in a source build. Expected: the button title, a comma and a space,
    /// then the caption exactly as written. Why: a screen reader reads the caption as a sentence of its own, so the
    /// caption keeps its capital letters and every name in it.
    @Test("the source build spoken label is the title, then the caption as written")
    func sourceBuildSpokenLabelKeepsTheCaption() {
        let expected = "Check for Updates…, This copy was built from source and does not update itself."
        #expect(UpdateWords.sourceBuildSpokenLabel == expected)
    }

    /// Input: every word the updater shows. Expected: none holds an em-dash. Why: the house rules keep the dash out of
    /// every word the app shows.
    @Test("no word the updater shows holds an em-dash")
    func noWordHoldsAnEmDash() {
        let words = [
            UpdateWords.checkTitle, UpdateWords.automaticTitle, UpdateWords.sourceBuildCaption,
            UpdateWords.menuTitle, UpdateWords.sourceBuildSpokenLabel
        ]
        #expect(words.allSatisfy { !$0.contains(Self.emDash) })
    }
}
