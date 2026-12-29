import Testing

@testable import TouchbaraCore

@Suite("The app view group id")
struct GroupIDAppViewTests {
    /// Input: `GroupID.appView`. Expected: equal to the id parsed from "touchbara-app-view".
    /// Why: the draft seam for app views names this group by that fixed id, and the id must stay a valid
    /// GroupID.
    @Test("the app view id is touchbara-app-view")
    func appViewID() throws {
        let expected = try #require(GroupID("touchbara-app-view"))
        #expect(GroupID.appView == expected)
    }
}
