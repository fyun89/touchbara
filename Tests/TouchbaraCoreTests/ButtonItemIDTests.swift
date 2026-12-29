import Testing

@testable import TouchbaraCore

/// A title, the button ids already taken, and the id the rule gives that title.
struct ButtonIDCase: Sendable {
    let title: String
    let taken: Set<String>
    let id: String
}

/// The id rule for buttons: an id is made once from the title, the way a group's id is.
@Suite("Button id rule")
struct ButtonItemIDTests {
    /// The titles and the ids they get. The comment above each group says why the group has the ids it has.
    private static let cases: [ButtonIDCase] = [
        // The words of the title, in lower case, joined by hyphens after "button-".
        ButtonIDCase(title: "Google Chrome", taken: [], id: "button-google-chrome"),
        // An accent folds away, as it does in a group's id.
        ButtonIDCase(title: "Café Notes", taken: [], id: "button-cafe-notes"),
        // Ids already taken: the first free number after the base.
        ButtonIDCase(title: "Notes", taken: ["button-notes", "button-notes-2"], id: "button-notes-3"),
        // A taken id that no button could ever have (it holds capitals) blocks nothing.
        ButtonIDCase(title: "Zoom", taken: ["Button-Zoom"], id: "button-zoom"),
        // A title with no word of its own takes the bare fallback, as a group does.
        ButtonIDCase(title: "⌘⌥", taken: [], id: "button"),
        ButtonIDCase(title: "", taken: [], id: "button")
    ]

    /// Input: each title in the table with the ids it lists as taken. Expected: the id in the table. Why: a button's id
    /// is made once from its title, so the same title gives the same id, and an id already in use is never given again.
    @Test(
        "a button id is button- and the title's words, with the first free number when taken",
        arguments: ButtonItemIDTests.cases)
    func buttonIDFollowsTheTitle(_ idCase: ButtonIDCase) {
        #expect(
            ButtonIdentity.freeID(base: ButtonIdentity.baseID(forTitle: idCase.title), taken: idCase.taken)
                == idCase.id)
    }
}
