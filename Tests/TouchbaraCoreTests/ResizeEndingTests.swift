import Testing

@testable import TouchbaraCore

/// How a resize drag ends and the draft it leaves. A release keeps the preview on the draft. Every other end (Esc, a
/// change of group, a width change, Done, quit, a lid, an owner write, an overlay that leaves mid-press) cancels it,
/// and the draft goes back to where the drag began, so a cancelled preview is never saved.
@Suite("How a resize drag ends")
struct ResizeEndingTests {
    /// The draft as the drag began, on one 60 point button `a` on a 1000 point bar, and the draft of a 22 point drag to
    /// the right, which widens `a` to 4 units.
    static func startAndPreview() throws -> (start: EditSession, preview: EditSession) {
        let config = EditFixtures.config(functionKeys: [EditFixtures.button("a", width: 60)])
        let start = try EditFixtures.session(config, width: 1000)
        let preview = try #require(ResizePreview.after(movedBy: 22, from: start, id: "a")).draft
        return (start, preview)
    }

    @Test("a release keeps the preview on the draft")
    func aReleaseKeepsThePreview() throws {
        // Input: the preview that widens a 60 point button to 82 points, and the mouse coming up. Expected: the draft
        // is the preview, and it is dirty, so Done saves the widened button. Why: the mouse coming up is the end of a
        // resize the user meant to keep.
        let (start, preview) = try Self.startAndPreview()
        let ended = ResizeEnding.released.draft(start: start, preview: preview)
        #expect(ended == preview)
        #expect(ended.isDirty)
    }

    @Test("a cancel puts the draft back to where the drag began")
    func aCancelRestoresTheStart() throws {
        // Input: the same preview, cancelled, for example by Esc or by a change of group. Expected: the draft is the
        // draft as the drag began, and it is clean. Why: a cancelled preview is never saved, so the draft must not
        // carry the widened button into the save.
        let (start, preview) = try Self.startAndPreview()
        let ended = ResizeEnding.cancelled.draft(start: start, preview: preview)
        #expect(ended == start)
        #expect(ended.isDirty == false)
    }
}
