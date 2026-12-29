import Foundation
import Testing

@testable import TouchbaraCore

/// A notice raises once per problem in a launch, so a menu open or a timer never repeats it.
@Suite("Config notices raise once per problem in a launch")
struct ConfigNoticeLogTests {
    /// A notice for a bad height in config.json, with the value given.
    static func heightNotice(_ value: String) -> ConfigNotice {
        let message = "bar.height '\(value)' is not a number. This run uses 40."
        let warning = ConfigWarning(field: "bar.height", message: message)
        return ConfigNotice(issue: .warning(warning), fileName: "config.json")
    }

    /// A notice for a file that is missing its version, in config.json.
    static let missingVersion = ConfigNotice(
        issue: .unusable(reason: "missing version"), fileName: "config.json")

    /// Input: a new log, and one notice. Expected: the notice raises. Why: a problem that has not
    /// been raised in this launch is raised.
    @Test("a new log raises a notice it has not seen")
    func newLogRaises() {
        var log = ConfigNoticeLog()
        let raised = log.shouldRaise(Self.heightNotice("tall"))
        #expect(raised)
    }

    /// Input: the same notice asked for three times. Expected: it raises the first time only. Why:
    /// a menu open or a timer asks again and must not repeat the notice.
    @Test("the same notice does not raise again in the same launch, however often it is asked")
    func sameNoticeRaisesOnce() {
        var log = ConfigNoticeLog()
        let first = log.shouldRaise(Self.heightNotice("tall"))
        let second = log.shouldRaise(Self.heightNotice("tall"))
        let third = log.shouldRaise(Self.heightNotice("tall"))
        #expect(first)
        #expect(!second)
        #expect(!third)
    }

    /// Input: a height notice, then a missing version notice, then each again. Expected: the first
    /// two raise, and neither repeats. Why: a different problem raises even after another one, and
    /// the first problem stays raised.
    @Test("a different notice raises after another one, and neither repeats")
    func differentNoticeRaises() {
        var log = ConfigNoticeLog()
        let height = log.shouldRaise(Self.heightNotice("tall"))
        let version = log.shouldRaise(Self.missingVersion)
        let heightAgain = log.shouldRaise(Self.heightNotice("tall"))
        let versionAgain = log.shouldRaise(Self.missingVersion)
        #expect(height)
        #expect(version)
        #expect(!heightAgain)
        #expect(!versionAgain)
    }

    /// Input: the same field with two different bad values. Expected: each value raises, since each
    /// is a different problem, and neither repeats. Why: a new bad value is new information for the
    /// user.
    @Test("the same field with another bad value is a different problem and raises")
    func anotherValueRaises() {
        var log = ConfigNoticeLog()
        let tall = log.shouldRaise(Self.heightNotice("tall"))
        let short = log.shouldRaise(Self.heightNotice("short"))
        let shortAgain = log.shouldRaise(Self.heightNotice("short"))
        #expect(tall)
        #expect(short)
        #expect(!shortAgain)
    }

    /// Input: a notice raised by one log, and a new log that starts a new launch. Expected: the new
    /// log raises the same notice again. Why: the log lasts for one launch only.
    @Test("a new log, which is a new launch, raises the same notice again")
    func newLogRaisesAgain() {
        var firstLaunch = ConfigNoticeLog()
        let firstRaised = firstLaunch.shouldRaise(Self.missingVersion)
        var secondLaunch = ConfigNoticeLog()
        let secondRaised = secondLaunch.shouldRaise(Self.missingVersion)
        #expect(firstRaised)
        #expect(secondRaised)
    }
}
