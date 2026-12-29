import Testing

@testable import TouchbaraCore

/// The app row of the status menu: the app in front, after the group rows, keyed Command-0, checked when
/// the app view is the view on the bar, and disabled while the bar is edited.
@Suite("The app row of the status menu")
struct AppViewMenuEntryTests {
    /// A preset of an app the built-in presets do not know, so the row's text comes from this fixture alone.
    static let notes = AppPreset(bundleID: "com.example.Notes", name: "Notes", buttons: [])

    /// The row for the fixture preset, with `selected` and `editing` as given. The tests that need no row
    /// call `AppViewMenuEntry.make` with a nil preset themselves.
    static func row(selected: GroupID = GroupID.appView, editing: Bool = false) -> AppViewMenuEntry? {
        AppViewMenuEntry.make(app: notes, selected: selected, editing: editing)
    }

    /// Input: no app in front with a preset (nil), with the app view selected. Expected: no row at all.
    /// Why: an app with no buttons has no app view to choose, so the menu leaves the row out.
    @Test("no preset gives no app row")
    func noPresetGivesNoRow() {
        #expect(AppViewMenuEntry.make(app: nil, selected: GroupID.appView, editing: false) == nil)
    }

    /// Input: the fixture preset "Notes" with bundle id "com.example.Notes", while a group is selected.
    /// Expected: a row titled "Notes", with that bundle id (the app draws its icon from it) and the key "0".
    /// Why: the row names the app the bar shows, and Command-0 is the key it takes after the group rows.
    @Test("a preset gives a row titled with the app name, its bundle id and Command-0")
    func presetGivesTitledRow() throws {
        let entry = try #require(Self.row(selected: PrebuiltGroups.functionKeys.id))
        #expect(entry.title == "Notes")
        #expect(entry.bundleID == "com.example.Notes")
        #expect(entry.keyEquivalent == "0")
    }

    /// Input: the same preset once with the app view selected and once with a group selected.
    /// Expected: checked in the first case only.
    /// Why: the check mark follows the view on the bar, so the app row is marked exactly when the app view
    /// is the one shown.
    @Test("the row is checked only when the app view is the selected view")
    func checkedOnlyWhenAppViewSelected() throws {
        let shown = try #require(Self.row(selected: GroupID.appView))
        let other = try #require(Self.row(selected: PrebuiltGroups.functionKeys.id))
        #expect(shown.isChecked)
        #expect(other.isChecked == false)
    }

    /// Input: the same preset while editing, and while not.
    /// Expected: disabled while editing, enabled otherwise.
    /// Why: while the bar is edited the app view is not on the bar, so a choice of the row would do nothing.
    @Test("the row is disabled while editing and enabled otherwise")
    func disabledWhileEditing() throws {
        let editing = try #require(Self.row(editing: true))
        let idle = try #require(Self.row(editing: false))
        #expect(editing.isEnabled == false)
        #expect(idle.isEnabled)
    }

    /// Input: the groups a config can hold (`GroupLimits.countRange`), with their rows, and the app row.
    /// Expected: no group row has the key "0", and the app row's key is not Settings' key (Command-comma).
    /// Why: Command-0 must not clash with a key the status menu already uses; the groups take "1" to "9".
    @Test("Command-0 is the key of no group row and not the Settings key")
    func commandZeroClashesWithNoKey() throws {
        let groups = GroupLimits.countRange.map { index in
            BarGroup(id: GroupID("g\(index)")!, name: "Group \(index)", items: [])
        }
        let groupKeys = GroupMenuEntries.make(groups: groups, selected: GroupID.appView, editing: false)
            .map(\.keyEquivalent)
        let entry = try #require(Self.row())
        #expect(groupKeys.contains(entry.keyEquivalent) == false)
        #expect(entry.keyEquivalent != SettingsMenuEntry.keyEquivalent)
    }
}
