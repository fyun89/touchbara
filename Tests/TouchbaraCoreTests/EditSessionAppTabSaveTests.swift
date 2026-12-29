import Foundation
import Testing

@testable import TouchbaraCore

/// What a save of an app tab writes: a signal save never makes a copy, every order of the steps keeps the
/// file within the limit, and reading what a save would write changes nothing in the session.
@Suite("What a save of an app tab writes")
struct EditSessionAppTabSaveTests {
    /// The steps a user and an outside write may take on a list with the app tab, in any order.
    private enum Step {
        /// An outside write fills the list with a sixteenth group.
        case outsideFill
        /// A button of the copy is moved.
        case editCopy
        /// A group is added from the Edit Bar.
        case addGroup
    }

    // Input: the copy changed by a move, then a button removed from the function-keys group, and a save on
    // a signal. Expected: the signal save holds the two groups of the config with the function-keys change,
    // no copy, and no group marked for an app. Why: a save on a signal is the one unasked save, so it never
    // makes a copy or a pin.
    @Test("a save on a signal writes the other tabs' changes, with no copy and no pin")
    func signalSaveWritesOtherTabsOnly() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        #expect(session.show(PrebuiltGroups.functionKeys.id) == .applied)
        let item = try EditAppTabFixtures.firstItemID(session)
        #expect(session.remove(item) == .applied)
        let signal = session.documentForSignalSave
        let expectedIDs = [PrebuiltGroups.functionKeys.id, PrebuiltGroups.mediaKeys.id]
        #expect(signal.groups.map(\.id) == expectedIDs)
        #expect(signal.groups.allSatisfy { $0.app == nil })
        #expect(signal.groups.first?.items.count == 1)
    }

    // Input: the three steps in each of the six orders on a list of fifteen plain groups: an outside write
    // fills the list, the copy is moved, and a group is added. Expected: after each order the save is
    // refused exactly when it would hold more than sixteen groups, and the signal save never holds more
    // than sixteen. Why: the file keeps the limit whatever order the user and an outside write take.
    @Test("for every order of an outside fill, a copy edit and a group add, the file keeps the limit")
    func everyOrderKeepsTheLimit() throws {
        let orders: [[Step]] = [
            [.outsideFill, .editCopy, .addGroup],
            [.outsideFill, .addGroup, .editCopy],
            [.editCopy, .outsideFill, .addGroup],
            [.editCopy, .addGroup, .outsideFill],
            [.addGroup, .outsideFill, .editCopy],
            [.addGroup, .editCopy, .outsideFill]
        ]
        let limit = GroupLimits.countRange.upperBound
        for order in orders {
            var session = try EditAppTabFixtures.plainTab(groups: 15)
            var entry = EditAppTabFixtures.entry
            for step in order {
                entry = try Self.take(step, on: &session, entry: entry, limit: limit)
            }
            let saved = session.documentToSave
            let refused = session.saveRefusal != nil
            #expect(
                refused == (saved.groups.count > limit), "a save is refused exactly past the limit: \(order)")
            #expect(
                session.documentForSignalSave.groups.count <= limit, "a signal save keeps the limit: \(order)"
            )
        }
    }

    /// Takes one step on `session`, and returns the bytes the file holds after it. An outside write moves
    /// them on.
    private static func take(
        _ step: Step, on session: inout EditSession, entry: Data, limit: Int
    ) throws -> Data {
        switch step {
        case .outsideFill:
            let filled = try EditAppTabFixtures.plainConfig(groups: limit)
            let event = ConfigWriteEvent(document: filled, data: Data("written".utf8), previousData: entry)
            return session.rebase(onto: event, entryData: entry) ?? entry
        case .editCopy:
            let copy = try #require(session.appTabID)
            #expect(session.show(copy) == .applied)
            let id = try EditAppTabFixtures.firstItemID(session)
            session.move(id, to: 1)
        case .addGroup:
            session.addGroup()
        }
        return entry
    }

    // Input: the copy changed by a move. Expected: reading what a save would write, its refusal and its pin
    // leaves the session as it was. Why: a failed or draft save leaves the running layout as it was, since
    // a save only reads the session, and the owner moves the session on only when a write lands.
    @Test("reading what a save would write changes nothing in the session")
    func readingSaveChangesNothing() throws {
        var session = try EditAppTabFixtures.chromeTab()
        let id = try EditAppTabFixtures.firstItemID(session)
        #expect(session.move(id, to: 1) == .applied)
        let before = session
        _ = session.documentToSave
        _ = session.documentForSignalSave
        _ = session.appPin
        _ = session.saveRefusal
        #expect(session == before)
    }
}
