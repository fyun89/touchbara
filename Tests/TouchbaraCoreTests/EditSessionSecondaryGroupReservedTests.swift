import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Edit session ids and the Secondary Group. The Secondary Group names a group by its id as text, so the id stays
/// taken while the config holds it, as a main view's id does, and a group added later never takes it.
@Suite("Edit session ids a Secondary Group names")
struct EditSessionSecondaryGroupReservedTests {
    /// The bar width of these tests: 1200 points, so no edit is refused for width.
    private static let barWidth: CGFloat = 1200

    /// The id a plain add takes when nothing holds it, and the id the next add takes when that one is taken.
    private static let newGroupID = GroupID("new-group")!
    private static let nextNewGroupID = GroupID("new-group-2")!

    /// The groups a and b in menu order, named "A" and "B", with the Secondary Group given.
    private static func abConfig(secondary: GroupID? = nil) -> ConfigDocument {
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
            BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")])
        ]
        return ConfigDocument(barHeight: 40, groups: groups, secondaryGroup: secondary)
    }

    /// Input: the groups a and b with the Secondary Group new-group, which no group holds, and one add. Expected:
    /// `reservedGroupIDs` holds new-group, and the add takes new-group-2. Why: the Secondary Group names new-group,
    /// so a group added now must not take that id, or the Secondary Group would silently point at the new group.
    @Test("a Secondary Group the draft names is reserved for an add")
    func aSecondaryGroupTheDraftNamesIsReserved() throws {
        var session = try EditFixtures.session(
            Self.abConfig(secondary: Self.newGroupID), layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.reservedGroupIDs.contains(Self.newGroupID), "the id is reserved")
        #expect(session.addGroup() == .added(Self.nextNewGroupID))
    }

    /// Input: the same config, a session on a, the draft's Secondary Group cleared, and then one add. Expected: the
    /// add takes new-group-2. Why: an id the start document names stays reserved even where the draft no longer
    /// names it, as a main view's id does, so clearing the Secondary Group in the draft does not free the id.
    @Test("a Secondary Group only the start document names is reserved")
    func aSecondaryGroupOnlyTheStartDocumentNamesIsReserved() throws {
        var session = try EditFixtures.session(
            Self.abConfig(secondary: Self.newGroupID), layer: GroupID("a")!, width: Self.barWidth)
        // The stand-in for an edit that clears the Secondary Group, which no edit of the session makes.
        session.resultingConfig.secondaryGroup = nil
        #expect(session.addGroup() == .added(Self.nextNewGroupID))
    }

    /// Input: the groups a and b with no Secondary Group, and one add. Expected: the add takes new-group. Why: a
    /// session that names no Secondary Group reserves nothing extra, so a plain first add keeps the plain id.
    @Test("a session with no Secondary Group still adds the plain new group id")
    func aSessionWithNoSecondaryGroupStillAddsThePlainId() throws {
        var session = try EditFixtures.session(Self.abConfig(), layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.addGroup() == .added(Self.newGroupID))
    }
}
