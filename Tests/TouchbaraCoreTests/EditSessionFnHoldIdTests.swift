import CoreGraphics
import Testing

@testable import TouchbaraCore

/// Edit session ids and the fn hold. The chosen group names a group by its id as text, so the id stays taken while
/// the config holds it, as a Secondary Group's id does, and a group added later never takes it.
@Suite("Edit session ids the fn hold names")
struct EditSessionFnHoldIdTests {
    /// The bar width of these tests: 1200 points, so no edit is refused for width.
    private static let barWidth: CGFloat = 1200

    /// The id a plain add takes when nothing holds it, and the id the next add takes when that one is taken.
    private static let newGroupID = GroupID("new-group")!
    private static let nextNewGroupID = GroupID("new-group-2")!

    /// The groups a and b in menu order, named "A" and "B", with the fn hold given.
    private static func abConfig(fnHold: FnHoldChoice) -> ConfigDocument {
        let groups = [
            BarGroup(id: GroupID("a")!, name: "A", items: [EditFixtures.button("a-button")]),
            BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")])
        ]
        return ConfigDocument(barHeight: 40, groups: groups, fnHold: fnHold)
    }

    /// Input: the groups a and b with the fn hold set to new-group, which no group holds, and one add. Expected:
    /// `reservedGroupIDs` holds new-group, and the add takes new-group-2. Why: the fn hold names new-group, so a
    /// group added now must not take that id, or holding fn would silently show the new group.
    @Test("a group the draft's fn hold names is reserved for an add")
    func aFnHoldGroupTheDraftNamesIsReserved() throws {
        var session = try EditFixtures.session(
            Self.abConfig(fnHold: .group(Self.newGroupID)), layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.reservedGroupIDs.contains(Self.newGroupID), "the id is reserved")
        #expect(session.addGroup() == .added(Self.nextNewGroupID))
    }

    /// Input: the same config, a session on a, the draft's fn hold set to nextGroup, and one add. Expected: the add
    /// takes new-group-2. Why: an id the start document names stays reserved where the draft no longer names it,
    /// as a Secondary Group's id does. The change to nextGroup is the stand-in for an edit the session never makes.
    @Test("a fn hold group only the start document names is reserved")
    func aFnHoldGroupOnlyTheStartDocumentNamesIsReserved() throws {
        var session = try EditFixtures.session(
            Self.abConfig(fnHold: .group(Self.newGroupID)), layer: GroupID("a")!, width: Self.barWidth)
        session.resultingConfig.fnHold = .nextGroup
        #expect(session.addGroup() == .added(Self.nextNewGroupID))
    }

    /// Input: the groups a and b with the fn hold set to nextGroup, and one add. Expected: the add takes new-group.
    /// Why: the next group names no group, so it reserves nothing extra and a plain first add keeps the plain id.
    @Test("a fn hold that names no group reserves nothing extra")
    func aNextGroupFnHoldReservesNothingExtra() throws {
        var session = try EditFixtures.session(
            Self.abConfig(fnHold: .nextGroup), layer: GroupID("a")!, width: Self.barWidth)
        #expect(session.addGroup() == .added(Self.newGroupID))
    }
}
