import Testing

@testable import TouchbaraCore

/// A switch button to `group`, 64 points wide as the old mode switch was. A switch is an ordinary item
/// of its group.
private func groupSwitch(_ group: GroupID, id: String = "mode-switch") -> BarItem {
    BarItem(id: id, kind: .button(.switchGroup(group)), width: .fixed(64))
}

/// A group id that no sample config holds. A switch to it is an ordinary custom item, so it is kept like any
/// other item.
private let missingGroup = GroupID("no-such-group")!

/// "No definition is lost": after a removal or a reset, every custom or changed item the group held is still in the
/// config, either on a group or in unused. Spacers are never kept, and built-ins come back from the defaults,
/// so neither counts as lost.
@Suite("No definition is lost by removing or resetting")
struct EditSessionSweepTests {
    /// Configs that cover the cases the keep rules treat differently: the defaults, custom and changed items, spacers,
    /// switch items to a group that exists and to a missing group, unused items, and an identical copy.
    private static let samples: [ConfigDocument] = [
        ConfigDocument.defaults,
        EditFixtures.config(functionKeys: [
            EditFixtures.button("x-app", title: "App"), EditFixtures.spacer("gap"),
            EditFixtures.button("f-custom"), groupSwitch(PrebuiltGroups.mediaKeys.id)
        ]),
        EditFixtures.config(functionKeys: [
            EditFixtures.button("a"), groupSwitch(missingGroup, id: "middle"),
            EditFixtures.button("b"), groupSwitch(missingGroup)
        ]),
        EditFixtures.config(functionKeys: [
            EditFixtures.button("a"), EditFixtures.button("b"), groupSwitch(missingGroup)
        ]),
        EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            controls: [EditFixtures.button("c1"), groupSwitch(missingGroup)]),
        EditFixtures.config(functionKeys: EditFixtures.functionKeysWithLockF5()),
        EditFixtures.config(
            functionKeys: EditFixtures.twoButtonLayer(),
            unused: [EditFixtures.button("old", title: "Old")]),
        EditFixtures.config(
            functionKeys: [EditFixtures.button("shared"), groupSwitch(PrebuiltGroups.mediaKeys.id)],
            controls: [EditFixtures.button("shared"), groupSwitch(PrebuiltGroups.functionKeys.id)])
    ]

    /// Everything a config holds: the items of every group and the unused items.
    private static func held(_ config: ConfigDocument) -> [BarItem] {
        config.groups.flatMap(\.items) + config.unused
    }

    /// The ids of the items in `before` that the edited config no longer accounts for.
    private static func lost(_ before: [BarItem], in config: ConfigDocument) -> [String] {
        let kept = held(config)
        return before.filter { item in
            item.kind != .spacer && !EditRules.isBuiltIn(item) && !kept.contains(item)
        }.map(\.id)
    }

    @Test("a sweep over each removal and reset keeps every custom or changed definition")
    func removalsAndResetsLoseNothing() throws {
        // Input: each of the eight sample configs, each of its two groups, every item of the group removed in turn
        // (with a reset after each), and the group reset alone. Expected: no custom or changed item the group held is
        // lost from the config. Why: a removal or a reset must never drop a definition the user can get back, so every
        // one is checked.
        for (number, config) in EditSessionSweepTests.samples.enumerated() {
            for layer in [PrebuiltGroups.functionKeys.id, PrebuiltGroups.mediaKeys.id] {
                let before = config.items(for: layer) ?? []
                for item in before {
                    var session = try #require(EditSession(config: config, layer: layer, barWidth: 1200))
                    session.remove(item.id)
                    let removed = EditSessionSweepTests.lost(before, in: session.resultingConfig)
                    #expect(removed.isEmpty, "sample \(number), remove \(item.id): lost \(removed)")
                    session.reset(layer)
                    let restored = EditSessionSweepTests.lost(before, in: session.resultingConfig)
                    #expect(restored.isEmpty, "sample \(number), remove \(item.id), reset: lost \(restored)")
                }
                var session = try #require(EditSession(config: config, layer: layer, barWidth: 1200))
                session.reset(layer)
                let reset = EditSessionSweepTests.lost(before, in: session.resultingConfig)
                #expect(reset.isEmpty, "sample \(number), reset \(layer.rawValue): lost \(reset)")
            }
        }
    }
}
