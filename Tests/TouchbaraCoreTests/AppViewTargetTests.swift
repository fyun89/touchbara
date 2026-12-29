import Testing

@testable import TouchbaraCore

/// The press target of an app view: the bundle id of the preset the view draws, which the press guard of its buttons
/// reads, so that a press goes on only while the app the view is for is in front.
@Suite("App view press target")
struct AppViewTargetTests {
    /// Input: Chrome's preset drawn at 1280 points on its first and on its second page. Expected: both contents
    /// target Chrome's bundle id. Why: every page of the view is for the same app, so a press on any page is guarded.
    @Test("the content of an app view targets the bundle id of its preset on every page")
    func contentTargetsItsPresetOnEveryPage() throws {
        let chrome = try #require(AppPresets.preset(for: "com.google.Chrome"))
        let first = AppViewContent(preset: chrome, width: 1280, page: 0)
        let second = AppViewContent(preset: chrome, width: 1280, page: 1)
        #expect(first.targetBundleID == "com.google.Chrome")
        #expect(second.targetBundleID == "com.google.Chrome")
    }

    /// Input: Herdr's preset drawn with the app view shown, and the same preset drawn while the bar is edited.
    /// Expected: the drawn content targets Herdr, and the edited bar draws no app view at all. Why: the target goes
    /// with the content on screen, so it never outlives the view it guards.
    @Test("the drawn app view targets its app, and an edited bar draws no app view")
    func drawnContentTargetsItsApp() throws {
        let herdr = try #require(AppPresets.preset(for: "dev.herdr.app"))
        let drawn = AppViewContent.drawn(
            isEditing: false, isAppViewShown: true, preset: herdr, width: 1280, page: 0)
        #expect(drawn?.targetBundleID == "dev.herdr.app")
        let edited = AppViewContent.drawn(
            isEditing: true, isAppViewShown: true, preset: herdr, width: 1280, page: 0)
        #expect(edited == nil, "an edited bar draws no app view, so there is no target to read")
    }
}
