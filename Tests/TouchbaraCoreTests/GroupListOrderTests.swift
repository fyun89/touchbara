import Testing

@testable import TouchbaraCore

@Suite("Group list order")
struct GroupListOrderTests {
    // Input: a version 2 file with three groups in the order coding, media-keys and function-keys, which is not the
    // shipped order. Expected: the document holds exactly those three groups, in that order. Why: the group switch
    // steps through the list in its order, so the file's order is the order the user sees, and the App Touch Bar is
    // not a group, so the list has no entry for it.
    @Test("a parsed three-group file keeps its groups in file order and offers exactly those")
    func groupsKeepTheirFileOrder() throws {
        let json = #"""
            {"version":2,"groups":[
              {"id":"coding","name":"Coding","items":[]},
              {"id":"media-keys","name":"Media Keys","items":[]},
              {"id":"function-keys","name":"Function Keys","items":[]}
            ]}
            """#
        let document = try #require(ConfigFixtures.document(ConfigFixtures.parse(json)))
        let expected = [ConfigFixtures.coding, ConfigFixtures.mediaKeys, ConfigFixtures.functionKeys]
        #expect(document.groups.map(\.id) == expected)
    }
}
