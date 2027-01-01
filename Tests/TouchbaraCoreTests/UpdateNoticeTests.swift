import Testing
import UserNotifications

@testable import TouchbaraCore

/// The update banner's rules: which found update gets a banner, the words the banner shows, the identifier and
/// the defaults key it is kept under, and which click opens the update window. The app posts and answers the
/// banner. These tests fix what it says and when, so a change to any of them shows up here first.
@Suite("Update notice")
struct UpdateNoticeTests {
    /// Input: a scheduled check finds version 0.3.0, and no banner for it was posted before. Expected: true, so
    /// one banner is posted. Why: a version found in the background is announced once, so the user learns of it
    /// without having to open the menu.
    @Test("a scheduled check that finds a new version posts its banner")
    func postsForANewScheduledVersion() {
        #expect(UpdateNotice.shouldNotify(version: "0.3.0", notified: [], userInitiated: false))
    }

    /// Input: a scheduled check finds 0.3.0, and 0.2.0 was announced before. Expected: true. Why: a newer
    /// version gets its own banner even when an older one was already announced.
    @Test("a new version still gets a banner after an older one was announced")
    func postsForANewVersionAfterAnOlderOne() {
        #expect(UpdateNotice.shouldNotify(version: "0.3.0", notified: ["0.2.0"], userInitiated: false))
    }

    /// Input: a scheduled check finds 0.3.0, and the notified list already holds 0.3.0. Expected: false. Why: a
    /// relaunch or the next day's check must not repeat the banner for a version the user was told about.
    @Test("a version whose banner was already posted gets no second banner")
    func skipsAVersionAlreadyNotified() {
        #expect(
            !UpdateNotice.shouldNotify(version: "0.3.0", notified: ["0.2.0", "0.3.0"], userInitiated: false))
    }

    /// Input: a scheduled check finds 0.3.0, and the notified list holds only 0.3, a different version.
    /// Expected: true. Why: the match is exact, so an earlier version whose text starts the new one never hides
    /// the new banner.
    @Test("only an exact version match counts as already notified")
    func matchesVersionsExactly() {
        #expect(UpdateNotice.shouldNotify(version: "0.3.0", notified: ["0.3"], userInitiated: false))
    }

    /// Input: the user starts a check from the menu or Settings, and it finds 0.3.0 that was never announced.
    /// Expected: false. Why: the update window opens at once for a check the user started, so a banner would
    /// only repeat it.
    @Test("a check the user started posts no banner")
    func noBannerForACheckTheUserStarted() {
        #expect(!UpdateNotice.shouldNotify(version: "0.3.0", notified: [], userInitiated: true))
    }

    /// Input: a check the user started finds 0.3.0, and nothing was announced before. Expected: no banner, and the
    /// announced list holds 0.3.0. Why: the user sees that version in the update window, so the record must keep it
    /// even though this check posts no banner.
    @Test("a check the user started records its version and posts no banner")
    func manualCheckRecordsItsVersionWithoutABanner() {
        #expect(
            UpdateNotice.sighting(of: "0.3.0", announced: [], userInitiated: true)
                == UpdateSighting(postsBanner: false, announced: ["0.3.0"]))
    }

    /// Input: a check the user started finds 0.3.0 and records it. The next day a scheduled check finds 0.3.0 again,
    /// with that record in place. Expected: no banner. Why: the user saw 0.3.0 the day before, so a banner now would
    /// announce a version the user already has.
    @Test("a version seen in a manual check gets no banner on the next scheduled check")
    func versionSeenInAManualCheckGetsNoBannerLater() {
        let firstCheck = UpdateNotice.sighting(of: "0.3.0", announced: [], userInitiated: true)
        #expect(
            UpdateNotice.sighting(of: "0.3.0", announced: firstCheck.announced, userInitiated: false)
                == UpdateSighting(postsBanner: false, announced: ["0.3.0"]))
    }

    /// Input: a scheduled check finds 0.3.0, and nothing was announced before. Expected: one banner, and the announced
    /// list holds 0.3.0. Why: the banner decision uses the list as it was before this check, so the version is
    /// announced and its banner still posts.
    @Test("a scheduled check records its version and posts its banner")
    func scheduledCheckRecordsItsVersionAndPostsABanner() {
        #expect(
            UpdateNotice.sighting(of: "0.3.0", announced: [], userInitiated: false)
                == UpdateSighting(postsBanner: true, announced: ["0.3.0"]))
    }

    /// Input: a scheduled check finds 0.3.0, and the announced list already holds 0.2.0 and 0.3.0. Expected: no
    /// banner, and the list is unchanged, with 0.3.0 listed once. Why: a version seen again must not be listed twice.
    @Test("a version already announced is listed once and gets no banner")
    func alreadyAnnouncedVersionIsNotListedTwice() {
        #expect(
            UpdateNotice.sighting(of: "0.3.0", announced: ["0.2.0", "0.3.0"], userInitiated: false)
                == UpdateSighting(postsBanner: false, announced: ["0.2.0", "0.3.0"]))
    }

    /// Input: a scheduled check finds 0.3.0, and the announced list holds only 0.3, a different version. Expected: one
    /// banner, and the list holds both 0.3 and 0.3.0. Why: the match is exact when recording too, so 0.3 does not
    /// stop 0.3.0 from being announced.
    @Test("only an exact version match counts as already announced")
    func announcedMatchIsExact() {
        #expect(
            UpdateNotice.sighting(of: "0.3.0", announced: ["0.3"], userInitiated: false)
                == UpdateSighting(postsBanner: true, announced: ["0.3", "0.3.0"]))
    }

    /// Input: the version 0.3.0. Expected: the title "Touchbara 0.3.0 is available". Why: the title names the
    /// version the feed gives, so the user knows which update the banner means.
    @Test("the banner title names the version")
    func titleNamesTheVersion() {
        #expect(UpdateWords.noticeTitle(version: "0.3.0") == "Touchbara 0.3.0 is available")
    }

    /// Input: none. Expected: the body "Click to see what's new and install it.". Why: the body says what a
    /// click on the banner does, and the approved words are kept exactly as written.
    @Test("the banner body is the approved sentence")
    func bodyIsTheApprovedSentence() {
        #expect(UpdateWords.noticeBody == "Click to see what's new and install it.")
    }

    /// Input: none. Expected: the identifier "update-available" and the defaults key "updateNotifiedVersions".
    /// Why: the identifier is how a click is recognised and the key is where the announced versions are kept
    /// across launches, so a change to either would lose a click or repeat the banner on every launch.
    @Test("the banner identifier and the defaults key keep their names")
    func identifierAndKeyKeepTheirNames() {
        #expect(UpdateNotice.identifier == "update-available")
        #expect(UpdateNotice.defaultsKey == "updateNotifiedVersions")
    }

    /// Input: the banner's identifier with the centre's default action, which is what a plain click reports.
    /// Expected: true, and the stored default action is the centre's own constant. Why: a plain click opens the
    /// update, and the stored constant must match the one the centre sends, or no click would open it.
    @Test("a plain click on the update banner opens the update")
    func plainClickOpensTheUpdate() {
        #expect(UpdateNotice.defaultAction == UNNotificationDefaultActionIdentifier)
        #expect(
            UpdateNotice.opensUpdate(
                identifier: "update-available", action: UNNotificationDefaultActionIdentifier))
    }

    /// Input: a dismiss of the banner, a custom action on it, and a plain click on a config notice
    /// ("newerVersion"). Expected: false for each. Why: only a plain click on the update banner opens the update.
    /// A dismiss must not open the window, and the config notices keep their own behavior.
    @Test("a dismiss, a custom action or a click on another notice opens nothing")
    func otherResponsesOpenNothing() {
        #expect(
            !UpdateNotice.opensUpdate(
                identifier: "update-available", action: UNNotificationDismissActionIdentifier))
        #expect(!UpdateNotice.opensUpdate(identifier: "update-available", action: "install"))
        #expect(
            !UpdateNotice.opensUpdate(
                identifier: "newerVersion", action: UNNotificationDefaultActionIdentifier))
    }

    /// Input: the banner's identifier "update-available", raised while the app is frontmost. Expected: true, so the
    /// banner shows as a banner and in the list. Why: the update banner is the one notice that shows while the app
    /// is active, so a user who is in Settings still hears of an update.
    @Test("the update banner shows while the app is frontmost")
    func updateBannerShowsWhileActive() {
        #expect(UpdateNotice.presentsWhileActive(identifier: UpdateNotice.identifier))
    }

    /// Input: the keys of two real config notices, a newer-version notice and an unusable-file notice, raised while
    /// the app is frontmost. Expected: false for each. Why: config notices keep today's behavior, which shows
    /// nothing while the app is frontmost, so this change does not start to show them.
    @Test("config notices get no presentation while the app is frontmost")
    func configNoticesStayHiddenWhileActive() {
        let newerVersion = ConfigNotice(issue: .newerVersion, fileName: "config.json")
        let unusable = ConfigNotice(
            issue: .unusable(reason: "the file is not valid"), fileName: "config.json")
        #expect(!UpdateNotice.presentsWhileActive(identifier: newerVersion.key))
        #expect(!UpdateNotice.presentsWhileActive(identifier: unusable.key))
    }
}
