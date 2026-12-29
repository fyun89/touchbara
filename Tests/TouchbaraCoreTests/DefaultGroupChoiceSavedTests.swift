import Foundation
import Testing

@testable import TouchbaraCore

/// The Default Group that the saved take-over setting stands for, which the Default Group pop-up selects: App
/// Group while take-over is on, and otherwise the group the document shows now, which is the saved main view,
/// or the first group when the saved one is gone. Nothing here writes a file.
@Suite("The Default Group that the saved take-over setting stands for")
struct SavedDefaultGroupChoiceTests {
    /// Input: take-over on, with media keys as the saved main view. Expected: App Group. Why: while the app's own
    /// buttons take the bar, the Default Group is App Group, whatever the main view holds.
    @Test("take-over on is App Group, whatever the main view holds")
    func takeOverOnIsAppGroup() {
        var document = ConfigDocument.defaults
        document.mainView = PrebuiltGroups.mediaKeys.id
        document.appViewsTakeOver = true
        #expect(DefaultGroupChoice.saved(takeOver: true, in: document) == .appGroup)
    }

    /// Input: take-over off, with media keys as the saved main view. Expected: the group media keys. Why: with
    /// App Group off, the Default Group is the group the bar shows, which is the saved main view.
    @Test("take-over off is the group the saved main view names")
    func takeOverOffIsTheSavedGroup() {
        var document = ConfigDocument.defaults
        document.mainView = PrebuiltGroups.mediaKeys.id
        document.appViewsTakeOver = false
        #expect(
            DefaultGroupChoice.saved(takeOver: false, in: document) == .group(PrebuiltGroups.mediaKeys.id))
    }

    /// Input: take-over off, and a saved main view that names a group the document lacks. Expected: the first
    /// group of the document, which is the group the bar shows. Why: a stale main view shows the first group, so
    /// the choice names the group on show and never a group the document lacks.
    @Test("take-over off with a main view the document lacks is the first group")
    func takeOverOffWithAStaleMainViewIsTheFirstGroup() throws {
        var document = ConfigDocument.defaults
        document.mainView = try BarViewsFixtures.groupID("gone")
        document.appViewsTakeOver = false
        #expect(
            DefaultGroupChoice.saved(takeOver: false, in: document) == .group(PrebuiltGroups.functionKeys.id))
    }
}
