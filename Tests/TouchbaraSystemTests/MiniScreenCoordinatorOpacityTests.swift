import Testing

@testable import TouchbaraCore
@testable import TouchbaraSystem

/// The two saved opacities on their way to the panel: read at the start, re-read when a setting changes, carried
/// by the notch scene of a hidden panel, and kept by a save that changes only the shown setting.
@Suite("Mini screen coordinator opacity")
struct MiniScreenCoordinatorOpacityTests {
    @Test("a start with stored opacities presents a scene that carries them")
    func startCarriesTheStoredOpacities() {
        // Input: the map opacity 0.5 and the window opacity 0.7 stored, a visible bar, then start. Expected: the
        // presented panel scene with both opacities as stored. Why: the start builds the scene from the stored
        // preferences, so the panel opens with the look the settings ask for and not with a look of its own.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .panel)
        #expect(rig.presenter.last?.scene.mapOpacity == 0.5)
        #expect(rig.presenter.last?.scene.windowOpacity == 0.7)
    }

    @Test("a change of the stored opacities reaches the panel at once, without animation")
    func settingsChangeReachesThePanel() {
        // Input: the panel shown at 0.5 and 0.7, then another writer stores 0.4 and 0.9, then the settings change.
        // Expected: the last presented scene with 0.4 and 0.9, presented without animation. Why: the sliders apply
        // live, so a new value must show at once and must not fade the whole panel in.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.store.stored = MiniScreenPreferences(mapOpacity: 0.4, windowOpacity: 0.9)
        rig.coordinator.settingsChanged()
        #expect(rig.presenter.last?.scene.mapOpacity == 0.4)
        #expect(rig.presenter.last?.scene.windowOpacity == 0.9)
        #expect(rig.presenter.last?.animated == false)
    }

    @Test("the notch scene of a hidden panel still carries the stored opacities")
    func hiddenPanelCarriesTheStoredOpacities() {
        // Input: the panel stored as hidden, with the opacities 0.5 and 0.7, then start. Expected: the notch
        // visibility and both opacities on the presented scene. Why: the coordinator presents the scene it built
        // whatever is visible, so the view can still read the settings it draws from.
        let stored = MiniScreenPreferences(isShown: false, mapOpacity: 0.5, windowOpacity: 0.7)
        let rig = CoordinatorRig(stored: stored)
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        #expect(rig.presenter.last?.scene.visibility == .notch)
        #expect(rig.presenter.last?.scene.mapOpacity == 0.5)
        #expect(rig.presenter.last?.scene.windowOpacity == 0.7)
    }

    @Test("hiding the panel saves the opacities unchanged")
    func hidingSavesTheOpacitiesUnchanged() {
        // Input: the panel shown at 0.5 and 0.7, then the hide command. Expected: the saved preferences hold the
        // panel hidden and still hold 0.5 and 0.7. Why: hiding changes only the shown setting, and each save reads
        // the stored values first, so a slider the user moved is never written back at its default.
        let rig = CoordinatorRig(stored: MiniScreenPreferences(mapOpacity: 0.5, windowOpacity: 0.7))
        rig.coordinator.setBar(MiniScreenFixtures.bar)
        rig.coordinator.start()
        rig.coordinator.handle(.hideMiniScreen)
        #expect(rig.store.saves.last?.isShown == false)
        #expect(rig.store.saves.last?.mapOpacity == 0.5)
        #expect(rig.store.saves.last?.windowOpacity == 0.7)
    }
}
