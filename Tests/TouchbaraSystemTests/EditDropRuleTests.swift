import Testing
import TouchbaraCore

@testable import TouchbaraSystem

@Suite("Edit drop rule")
struct EditDropRuleTests {
    /// A 1000 pt bar with three buttons on the function keys group, beside the media keys group.
    private static func session(unused: [BarItem] = []) -> EditSession? {
        let functionKeys = BarGroup(
            id: PrebuiltGroups.functionKeys.id, name: PrebuiltGroups.functionKeys.name,
            items: [button("a"), button("b"), button("c")])
        let config = ConfigDocument(
            barHeight: 30, groups: [functionKeys, PrebuiltGroups.mediaKeys], unused: unused)
        return EditSession(config: config, layer: functionKeys.id, barWidth: 1000)
    }

    private static func button(_ id: String, width: ItemWidth? = nil) -> BarItem {
        BarItem(id: id, kind: .button(.mediaKey(.previous)), symbol: "backward.fill", width: width)
    }

    private static func placedSession(_ result: EditDropResult) -> EditSession? {
        if case .placed(let session) = result {
            return session
        }
        return nil
    }

    private static func refusal(_ result: EditDropResult) -> EditRefusal? {
        if case .refused(let reason) = result {
            return reason
        }
        return nil
    }

    @Test("a move to the far right puts the item after the last item")
    func moveToTheFarRight() throws {
        let start = try #require(Self.session())
        let placed = try #require(Self.placedSession(EditDropRule.move("a", in: start, toX: 990)))
        #expect(placed.items.map(\.id) == ["b", "c", "a"])
    }

    @Test("a move to the far left puts the item first")
    func moveToTheFarLeft() throws {
        let start = try #require(Self.session())
        let placed = try #require(Self.placedSession(EditDropRule.move("c", in: start, toX: 0)))
        #expect(placed.items.map(\.id) == ["c", "a", "b"])
    }

    @Test("moving an item that is not on the layer is refused")
    func moveOfAnUnknownItem() throws {
        let start = try #require(Self.session())
        let result = EditDropRule.move("missing", in: start, toX: 500)
        #expect(Self.refusal(result) == .unknownItem)
    }

    @Test("an inventory entry dropped at the left end is inserted first")
    func insertAtTheLeftEnd() throws {
        let start = try #require(Self.session(unused: [Self.button("u")]))
        let entry = try #require(start.inventory.firstIndex { $0.id == "u" })
        let placed = try #require(
            Self.placedSession(EditDropRule.insert(inventoryEntry: entry, in: start, toX: 0)))
        #expect(placed.items.map(\.id).first == "u")
        #expect(placed.items.count == 4)
    }

    @Test("an inventory entry that does not exist is refused as an invalid index")
    func insertOfAMissingEntry() throws {
        let start = try #require(Self.session())
        let result = EditDropRule.insert(inventoryEntry: 99, in: start, toX: 0)
        #expect(Self.refusal(result) == .invalidIndex)
    }

    @Test("an item that would not fit the bar is refused as a full bar")
    func insertIntoAFullBar() throws {
        let huge = Self.button("huge", width: .fixed(2000))
        let start = try #require(Self.session(unused: [huge]))
        let entry = try #require(start.inventory.firstIndex { $0.id == "huge" })
        let result = EditDropRule.insert(inventoryEntry: entry, in: start, toX: 0)
        #expect(Self.refusal(result) == .barFull)
    }
}
