import Testing

@testable import TouchbaraCore

/// The key two group names are compared by: which names the reader counts as one name, and so which two
/// names no config may carry at once. An accent is a letter of its own, so `Caf` with an acute e and `Cafe`
/// are two names, while case is folded for every script. Both tests pass today: they pin the key against
/// drift.
@Suite("Config reader group name key")
struct ConfigDocumentAccentNameTests {
    /// Input: groups named `Caf\u{E9}`, an acute e, and named `Cafe`, each with an id of its own.
    /// Expected: both kept, no refusal. Why: an accent is a different letter, so the reader keeps both, as
    /// the name field accepts `Cafe` beside `Caf\u{E9}`.
    @Test("names that differ only by an accent are both kept")
    func namesThatDifferOnlyByAnAccentAreBothKept() {
        let groups = [
            ConfigDocumentRefusalTests.group("cafe-accent", "Caf\u{E9}"),
            ConfigDocumentRefusalTests.group("cafe", "Cafe")
        ]
        #expect(ConfigDocumentRefusalTests.refusal(ConfigDocument(groups: groups)) == nil)
    }

    /// Input: two groups named with one Cyrillic letter in two cases, U+0416 the capital and U+0436 the
    /// small one, each with an id of its own. Expected: refused with "two groups are named
    /// '\u{436}'". Why: the reader folds case for every script, as the name field does.
    @Test("names that differ only in non-Latin case are refused")
    func namesThatDifferOnlyInNonLatinCaseAreRefused() {
        let groups = [
            ConfigDocumentRefusalTests.group("cyrillic-upper", "\u{416}"),
            ConfigDocumentRefusalTests.group("cyrillic-lower", "\u{436}")
        ]
        let reason = ConfigDocumentRefusalTests.refusal(ConfigDocument(groups: groups))
        #expect(reason == "two groups are named '\u{436}'")
    }
}
