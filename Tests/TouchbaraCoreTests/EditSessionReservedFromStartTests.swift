import CoreGraphics
import Testing

@testable import TouchbaraCore

/// The bar width the tests of this file use: 1200 points. A config of two or more groups draws the implicit
/// 148 point group switch, so the bar is wide enough that no edit is refused for width.
private let startBarWidth: CGFloat = 1200

/// A `switchGroup` button with the item id `id`, which goes to the group `target` names. A switch button is
/// an ordinary item of its group, and it names a target whether or not the config has a group of that id.
private func switchButton(_ id: String, target: GroupID) -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(target)), title: "To \(target.rawValue)")
}

/// The config the tests of this file share: the groups `a` and `b` in menu order, named "A" and "B", 40
/// points tall, with one 100 point button on `b`. The items of `a`, the unused list, the main view and the
/// app pins take whatever a test passes, so a test can name a group id that no group of the config has.
private func abConfig(
    itemsOnA: [BarItem] = [EditFixtures.button("a-button")], unused: [BarItem] = [],
    mainView: GroupID? = nil, appMainViews: [String: String] = [:]
) -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("a")!, name: "A", items: itemsOnA),
        BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")])
    ]
    return ConfigDocument(
        barHeight: 40, groups: groups, unused: unused, mainView: mainView, appMainViews: appMainViews)
}

/// The config the removal tests share: the group `new-group` named "Coding" with one button of its own, and
/// then the group `b` named "B" with one button. The name "Coding" leaves the fresh name "New Group" free, so
/// the id rule alone decides which id a later add takes.
private func codingConfig(appMainViews: [String: String] = [:]) -> ConfigDocument {
    let groups = [
        BarGroup(id: GroupID("new-group")!, name: "Coding", items: [EditFixtures.button("coding-button")]),
        BarGroup(id: GroupID("b")!, name: "B", items: [EditFixtures.button("b-button")])
    ]
    return ConfigDocument(barHeight: 40, groups: groups, appMainViews: appMainViews)
}

/// The group ids an add has to leave free, read from the document the session started with as well as from
/// the draft, so an id the draft stops naming stays taken while the start document still names it. The tests
/// below change the draft by hand, and the add answers `new-group-2`.
@Suite("Edit session ids the start document names")
struct EditSessionReservedFromStartTests {
    /// Input: the groups `new-group` named "Coding" and `b` named "B", a session on `b`, the removal of
    /// `new-group`, and then one `addGroup()`. Expected: the removal is `.applied`, `reservedGroupIDs` still
    /// holds `new-group`, and the add is `.added(new-group-2)`. Why: taking Coding away and then adding must
    /// not hand out `new-group` again while anything still refers to it.
    @Test("a group id a removal just freed is not reused by the next add")
    func removedGroupIDIsNotReusedByAnAdd() throws {
        var session = try EditFixtures.session(codingConfig(), layer: GroupID("b")!, width: startBarWidth)
        #expect(session.removeGroup(GroupID("new-group")!) == .applied)
        #expect(session.reservedGroupIDs.contains(GroupID("new-group")!))
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the same two groups with an app pin on `new-group`, a session on `b`, the removal of
    /// `new-group`, and then one `addGroup()`. Expected: the removal is `.applied`, the draft holds no pin at
    /// all, and the add is `.added(new-group-2)`. Why: the removal drops the pin from the draft, but the
    /// config owner still holds it and carries it onto the draft at save, so the id stays taken.
    @Test("a removed group an app is pinned to is not reused by the next add")
    func removedGroupWithPinnedAppIsNotReused() throws {
        let pinned = ["com.apple.Terminal": "new-group"]
        var session = try EditFixtures.session(
            codingConfig(appMainViews: pinned), layer: GroupID("b")!, width: startBarWidth)
        #expect(session.removeGroup(GroupID("new-group")!) == .applied)
        #expect(session.resultingConfig.appMainViews.isEmpty)
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the groups `a` and `b` with an app pin on `new-group`, an id no group has, a session on `a`,
    /// the pin dropped from the draft, and then one `addGroup()`. Expected: `.added(new-group-2)`. Why: an
    /// app pin is a group the config names by id as text, and the config owner holds that pin and carries it
    /// onto the draft at save, so the id stays taken even where the draft does not name it any more.
    @Test("an app pin only the start document names is reserved")
    func appPinOnlyTheStartNamesIsReserved() throws {
        let pinned = ["com.apple.Terminal": "new-group"]
        var session = try EditFixtures.session(
            abConfig(appMainViews: pinned), layer: GroupID("a")!, width: startBarWidth)
        // The stand-in for any edit that takes the pin off the draft, which none of today's edits does.
        session.resultingConfig.appMainViews = [:]
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the groups `a` and `b` with the main view `new-group`, the draft of the main view cleared, and
    /// then one `addGroup()`. Expected: `.added(new-group-2)`. Why: the main view is a group the config names
    /// by id, so an id the draft stops naming is still the id the start document names.
    @Test("a main view only the start document names is reserved")
    func mainViewOnlyTheStartNamesIsReserved() throws {
        var session = try EditFixtures.session(
            abConfig(mainView: GroupID("new-group")!), layer: GroupID("a")!, width: startBarWidth)
        // The stand-in for any edit that clears the main view, which none of today's edits does.
        session.resultingConfig.mainView = nil
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the group `a` holding a switch button that targets `new-group`, the group `b` holding a plain
    /// button, the draft of `a` emptied of that button, and then one `addGroup()`. Expected:
    /// `.added(new-group-2)`. Why: a switch button names its target wherever it sits, so the target of a
    /// button the draft no longer holds is still an id the start document names, or a new group would take
    /// that id and the button would go to another group.
    @Test("a switch target only the start document names is reserved")
    func switchTargetOnAGroupOnlyTheStartNamesIsReserved() throws {
        let toNew = switchButton("to-new", target: GroupID("new-group")!)
        var session = try EditFixtures.session(
            abConfig(itemsOnA: [toNew]), layer: GroupID("a")!, width: startBarWidth)
        // The stand-in for any edit that takes the switch button off the group.
        session.resultingConfig.groups[0] = BarGroup(id: GroupID("a")!, name: "A", items: [])
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the groups `a` and `b` with plain buttons, a switch button in `unused` that targets
    /// `new-group`, `unused` emptied, and then one `addGroup()`. Expected: `.added(new-group-2)`. Why: an
    /// item of `unused` is still in the config, so a button waiting there names its group as much as a button
    /// on a group does, and emptying `unused` in the draft does not free the id the start document names.
    @Test("a switch target in unused only the start document names is reserved")
    func switchTargetInUnusedOnlyTheStartNamesIsReserved() throws {
        let toNew = switchButton("to-new", target: GroupID("new-group")!)
        var session = try EditFixtures.session(
            abConfig(unused: [toNew]), layer: GroupID("a")!, width: startBarWidth)
        // The stand-in for any edit that takes the item out of `unused`.
        session.resultingConfig.unused = []
        #expect(session.addGroup() == .added(GroupID("new-group-2")!))
    }

    /// Input: the groups `a` and `b`, nothing naming `new-group` anywhere, and one `addGroup()`. Expected:
    /// `.added(new-group)`. Why: reserving every id the start document names must not hand out `-2` ids when
    /// nothing names `new-group`, so a plain first add keeps the plain id.
    @Test("a session that changes nothing still adds the plain new group id")
    func anUntouchedSessionStillAddsNewGroup() throws {
        var session = try EditFixtures.session(abConfig(), layer: GroupID("a")!, width: startBarWidth)
        #expect(session.addGroup() == .added(GroupID("new-group")!))
    }
}
