import Foundation
import Testing

@testable import TouchbaraCore

/// The one note line of the button sheet for a picture the config names but cannot read:
/// "The picture is missing. Choose it again." It shows in an edit only, the button stays and Add or OK stays
/// allowed, and the note of the target or of the title comes first, since those fields are above the icon.
@Suite("Button sheet note for a missing picture")
struct ButtonSheetPictureNoteTests {
    /// The app file the builder stores for Google Chrome.
    private static let chrome = URL(string: "file:///Applications/Google%20Chrome.app")!
    /// A picture name in the form the builder gives it.
    private static let pictureName = "button-chrome-1a2b3c4d.png"
    /// The sentence the sheet shows for the missing picture.
    private static let missingNote = "The picture is missing. Choose it again."

    /// An Open App draft for Chrome whose icon is the picture above.
    private static func pictureDraft() -> ButtonDraft {
        var draft = ButtonDraft()
        draft.chooseApp(chrome)
        draft.apply(.icon(.picture(pictureName)))
        return draft
    }

    /// Input: an edit of a picture button whose picture cannot be read, and nothing else wrong. Expected:
    /// that sentence is the note, and Add or OK stays allowed. Why: the button stays with its picture name,
    /// so the user can choose the picture again or press OK without it.
    @Test("an edit whose picture cannot be read shows the missing note, and OK stays allowed")
    func missingPictureShowsItsNote() {
        let state = ButtonSheetState.answer(
            draft: Self.pictureDraft(), mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false,
            pictureIsMissing: true)
        #expect(state.note == Self.missingNote)
        #expect(state.canConfirm)
    }

    /// Input: the same edit with the picture readable. Expected: no note. Why: the sentence shows only when the
    /// picture is missing.
    @Test("a readable picture shows no note")
    func readablePictureShowsNoNote() {
        let state = ButtonSheetState.answer(
            draft: Self.pictureDraft(), mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false,
            pictureIsMissing: false)
        #expect(state.note == nil)
    }

    /// Input: a picture button whose address field is not a valid web address and whose picture is missing.
    /// Expected: the address note, not the picture note. Why: the address field sits above the icon, so its
    /// note is the one the sheet shows, one note at a time.
    @Test("the note of the target comes before the note of the picture")
    func targetNoteComesFirst() {
        var draft = ButtonDraft(type: .openWebsite)
        draft.setWebsite("git hub.com")
        draft.apply(.icon(.picture(Self.pictureName)))
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false,
            pictureIsMissing: true)
        #expect(state.note == ButtonDraft.websiteNote)
    }

    /// Input: a picture button whose title is blank and whose picture is missing. Expected: the title note.
    /// Why: the title sits above the icon, so its note comes before the picture's.
    @Test("the note of the title comes before the note of the picture")
    func titleNoteComesBeforeThePictureNote() {
        var draft = Self.pictureDraft()
        draft.setTitle("")
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false,
            pictureIsMissing: true)
        #expect(state.note == ButtonDraft.titleNote)
    }

    /// Input: a symbol button, with the missing flag set. Expected: no note. Why: the note belongs to a picture
    /// icon only, so a symbol never shows it.
    @Test("a symbol icon never shows the picture note")
    func symbolShowsNoPictureNote() {
        var draft = ButtonDraft(type: .sendShortcut)
        draft.setShortcut(ButtonShortcut(keyCode: 35, modifiers: [.command]))
        let state = ButtonSheetState.answer(
            draft: draft, mode: .edit(groups: 1), appIsMissing: false, isReadOnly: false,
            pictureIsMissing: true)
        #expect(state.note == nil)
    }

    /// Input: a new button whose picture the sheet cannot read, with the missing flag set. Expected: no note.
    /// Why: the missing picture sentence belongs to an edit of a saved button, since a picture chosen for a
    /// new button is held in memory and is never missing.
    @Test("a new button never shows the picture note")
    func newButtonShowsNoPictureNote() {
        let state = ButtonSheetState.answer(
            draft: Self.pictureDraft(), mode: .new, appIsMissing: false, isReadOnly: false,
            pictureIsMissing: true)
        #expect(state.note == nil)
    }
}
