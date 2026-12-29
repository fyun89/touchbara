import Testing

@testable import TouchbaraCore

/// Edit Bar opens the entry of the view on screen, read from the one config document that its session
/// opens on. A hand edit can make the file and the memory differ, so an entry read from one document and a
/// opened on the other would open the wrong copy. Every document here is built from the presets and the edit fixtures.
@Suite("Edit Bar opening from one document: the entry and the session read the same config")
struct AppEditOpenDocumentTests {
    /// A config whose only group is Chrome's copy, named "Chrome", fitted at the test width.
    private static func copyDocument(copy: GroupID) throws -> ConfigDocument {
        let fitted = AppCopy.fittedItems(of: try EditAppTabFixtures.chrome(), width: EditAppTabFixtures.width)
        let group = BarGroup(id: copy, name: "Chrome", items: fitted, app: EditAppTabFixtures.chromeBundleID)
        return ConfigDocument(barHeight: 40, groups: [group], unused: [])
    }

    // Input: Chrome's built-in view on screen, and a document that holds Chrome's copy. Expected: the entry is that
    // copy's tab, and the session opens on the copy with no provisional app tab. Why: the document holds the copy, so
    // Edit Bar opens it. A provisional app tab would make a second copy, named "Chrome 2", beside the file's own copy.
    @Test("a document that holds Chrome's copy opens that copy, not a provisional app tab")
    func aDocumentHoldingTheCopyOpensTheCopy() throws {
        let copy = try EditAppTabFixtures.groupID("chrome-copy")
        let chrome = try EditAppTabFixtures.chrome()
        let start = AppEditStart(onScreen: .appView, preset: chrome, reservesAppSwitch: false)
        let opened = try #require(
            AppEditOpen.open(
                start, config: try Self.copyDocument(copy: copy), barWidth: EditAppTabFixtures.width,
                offers: { _ in [] }))
        #expect(opened.entry == .copyTab(copy))
        #expect(opened.session.layer == copy)
        #expect(opened.session.appTabID == nil)
    }

    // Input: Chrome's built-in view on screen, and a document of two plain groups with no copy of Chrome. Expected: the
    // entry is Chrome's app tab, and the session holds that tab as the provisional copy. Why: a copy that does not
    // exist yet is made by the provisional app tab, which opens on the same document the entry was read from.
    @Test("a document with no copy of Chrome opens Chrome's provisional app tab")
    func aDocumentWithNoCopyOpensTheAppTab() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let document = try EditAppTabFixtures.plainConfig(groups: 2)
        let start = AppEditStart(onScreen: .appView, preset: chrome, reservesAppSwitch: false)
        let opened = try #require(
            AppEditOpen.open(
                start, config: document, barWidth: EditAppTabFixtures.width, offers: { _ in [] }))
        #expect(opened.entry == .appTab(chrome))
        #expect(opened.session.appTabID != nil)
        #expect(opened.session.layer == opened.session.appTabID)
    }

    // Input: as above, but the document holds a plain group named "Chrome" that is not Chrome's copy. Expected: the
    // provisional copy is named "Chrome 2", since the document's own "Chrome" is taken. Why: the provisional copy is
    // named against the groups of the document the session opens on, so it never takes a name the file already uses.
    @Test("the provisional copy takes a name the document leaves free")
    func theProvisionalCopyAvoidsAGroupNameOfTheDocument() throws {
        let chrome = try EditAppTabFixtures.chrome()
        let named = BarGroup(
            id: try EditAppTabFixtures.groupID("named"), name: "Chrome", items: [EditFixtures.button("b-1")])
        let document = ConfigDocument(barHeight: 40, groups: [named], unused: [])
        let start = AppEditStart(onScreen: .appView, preset: chrome, reservesAppSwitch: false)
        let opened = try #require(
            AppEditOpen.open(
                start, config: document, barWidth: EditAppTabFixtures.width, offers: { _ in [] }))
        let tab = try #require(opened.session.appTabID)
        let name = opened.session.resultingConfig.groups.first { $0.id == tab }?.name
        #expect(name == "Chrome 2")
    }

    // Input: a view on screen that names a group the document does not hold, with no app in front. Expected: nothing
    // opens. Why: Edit Bar cannot open a group the file does not hold, so the start is refused, as an entry that names
    // no group is refused.
    @Test("a view naming a group the document does not hold opens nothing")
    func aViewNamingNoGroupOpensNothing() throws {
        let missing = try EditAppTabFixtures.groupID("missing")
        let document = try EditAppTabFixtures.plainConfig(groups: 1)
        let start = AppEditStart(onScreen: missing, preset: nil, reservesAppSwitch: false)
        let opened = AppEditOpen.open(
            start, config: document, barWidth: EditAppTabFixtures.width, offers: { _ in [] })
        #expect(opened == nil)
    }
}
