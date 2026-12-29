import Testing

@testable import TouchbaraCore

/// The ids of builder buttons: made once from the title, "button-" and the title's words, and
/// made unique across every group and Hidden, so a second button with the same title gets "-2" and then "-3".
@Suite("Ids of builder buttons")
struct ButtonIdentityTests {
    /// Input: the titles "GitHub", "Café" and "github.com". Expected: "button-github", "button-cafe" and
    /// "button-github-com". Why: the words are folded to a to z and 0 to 9, accents go, and every other
    /// character is a break between words, the way group ids are made.
    @Test("the id is the title's words, folded and joined by hyphens")
    func idIsTheTitleWords() {
        #expect(ButtonIdentity.baseID(forTitle: "GitHub") == "button-github")
        #expect(ButtonIdentity.baseID(forTitle: "Café") == "button-cafe")
        #expect(ButtonIdentity.baseID(forTitle: "github.com") == "button-github-com")
    }

    /// Input: the title " Save As " with extra spaces. Expected: "button-save-as". Why: runs of spaces are
    /// one break, so the id has single hyphens only.
    @Test("runs of spaces make single hyphens")
    func runsOfSpacesMakeSingleHyphens() {
        #expect(ButtonIdentity.baseID(forTitle: "  Save   As  ") == "button-save-as")
    }

    /// Input: the titles "⌘←" and "1234", which hold no letter a to z. Expected: "button" for both. Why: such
    /// a title leaves no word an id could be built from, so the id falls back to the kind's name, as group
    /// ids do.
    @Test("a title with no letter a to z takes the plain id")
    func titleWithoutLetterTakesThePlainID() {
        #expect(ButtonIdentity.baseID(forTitle: "⌘←") == "button")
        #expect(ButtonIdentity.baseID(forTitle: "1234") == "button")
    }

    /// Input: the base "button-github" with no id taken, then taken, then taken with "-2" as well. Expected:
    /// the base itself, then "button-github-2", then "button-github-3". Why: a new id is the first free one
    /// of the base and its numbered forms, so two buttons with one title never share an id.
    @Test("a taken id gets the first free number")
    func takenIDGetsTheFirstFreeNumber() {
        #expect(ButtonIdentity.freeID(base: "button-github", taken: []) == "button-github")
        #expect(ButtonIdentity.freeID(base: "button-github", taken: ["button-github"]) == "button-github-2")
        #expect(
            ButtonIdentity.freeID(base: "button-github", taken: ["button-github", "button-github-2"])
                == "button-github-3")
    }
}
