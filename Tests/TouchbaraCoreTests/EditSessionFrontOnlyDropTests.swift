import Testing

@testable import TouchbaraCore

/// A key button of an app's preset works only while its app is in front, so the bar may not show it with no
/// app in front. A drop of such a button onto the Default Group, the Secondary Group or the group holding
/// fn is refused, with a note that names the use and the app. These tests pin the
/// Core value; the popup wires it.
@Suite("A drop of a button that works only with its app in front is refused on a chosen group")
struct EditSessionFrontOnlyDropTests {
    /// The key button of Chrome's preset, which works only with Chrome in front, read from the preset.
    private static func chromeButton() throws -> BarItem {
        let preset = try #require(AppPresets.preset(for: "com.google.Chrome"))
        return try #require(preset.items.first { AppCopy.pressTarget(for: $0) != nil })
    }

    /// The key button of Safari's preset, which works only with Safari in front, read from the preset.
    private static func safariButton() throws -> BarItem {
        let preset = try #require(AppPresets.preset(for: "com.apple.Safari"))
        return try #require(preset.items.first { AppCopy.pressTarget(for: $0) != nil })
    }

    /// A session over the two fixture groups, after `choose` sets which groups the config chooses.
    private static func session(choosing choose: (inout ConfigDocument) -> Void) throws -> EditSession {
        var config = EditFixtures.config(functionKeys: EditFixtures.twoButtonLayer())
        choose(&config)
        return try EditFixtures.session(config, width: 1200)
    }

    // Input: Chrome's key button dropped onto the function-keys group, which the config chooses as the
    // Default Group. Expected: a drop with the Default use, the app "Chrome" and the note "Not on the
    // Default group: works only with Chrome in front". Why: the Default Group shows with no app in front,
    // so the button would show where it cannot work.
    @Test("a front-only button on the Default group is refused, with the Default note")
    func frontOnlyOnDefaultIsRefused() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session { $0.mainView = functionKeys }
        let button = try Self.chromeButton()
        let drop = try #require(session.frontOnlyDrop(of: button, onto: functionKeys))
        #expect(drop.use == .defaultGroup)
        #expect(drop.app == "Chrome")
        #expect(drop.note == "Not on the Default group: works only with Chrome in front")
    }

    // Input: Chrome's key button dropped onto the media-keys group, which the config chooses as the
    // Secondary Group, with the function-keys group as the Default. Expected: the Secondary use and the
    // note "Not on the Secondary group: works only with Chrome in front". Why: the Secondary Group shows
    // with no app in front, as the Default Group does.
    @Test("a front-only button on the Secondary group is refused, with the Secondary note")
    func frontOnlyOnSecondaryIsRefused() throws {
        let mediaKeys = PrebuiltGroups.mediaKeys.id
        let session = try Self.session {
            $0.mainView = PrebuiltGroups.functionKeys.id
            $0.secondaryGroup = mediaKeys
        }
        let button = try Self.chromeButton()
        let drop = try #require(session.frontOnlyDrop(of: button, onto: mediaKeys))
        #expect(drop.use == .secondaryGroup)
        #expect(drop.note == "Not on the Secondary group: works only with Chrome in front")
    }

    // Input: Chrome's key button dropped onto the media-keys group, which the config chooses as the group
    // holding fn. Expected: the holding fn use and the note "Not on the Holding fn group: works only with
    // Chrome in front". Why: the group holding fn shows while fn is held, with no app in front, so the same
    // rule holds for it.
    @Test("a front-only button on the group holding fn is refused, with the Holding fn note")
    func frontOnlyOnHoldingFnIsRefused() throws {
        let mediaKeys = PrebuiltGroups.mediaKeys.id
        let session = try Self.session { $0.fnHold = .group(mediaKeys) }
        let button = try Self.chromeButton()
        let drop = try #require(session.frontOnlyDrop(of: button, onto: mediaKeys))
        #expect(drop.use == .holdingFn)
        #expect(drop.note == "Not on the Holding fn group: works only with Chrome in front")
    }

    // Input: the media-keys group chosen both as the Default Group and as the Secondary Group, and Chrome's
    // key button dropped onto it. Expected: the Default use, since it is named first. Why: one note says
    // one use, and the Default Group is the first use a group is chosen for.
    @Test("when a group is chosen for two uses, the Default note names it")
    func defaultNoteWinsWhenChosenTwice() throws {
        let mediaKeys = PrebuiltGroups.mediaKeys.id
        let session = try Self.session {
            $0.mainView = mediaKeys
            $0.secondaryGroup = mediaKeys
        }
        let button = try Self.chromeButton()
        let drop = try #require(session.frontOnlyDrop(of: button, onto: mediaKeys))
        #expect(drop.use == .defaultGroup)
    }

    // Input: Safari's key button dropped onto the function-keys group, the chosen Default Group. Expected:
    // the app is named "Safari", so the note reads "Not on the Default group: works only with Safari in
    // front". Why: the note names the app whose button it is, not the group's own app.
    @Test("the note names the app of the dropped button")
    func noteNamesTheDroppedButtonsApp() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session { $0.mainView = functionKeys }
        let button = try Self.safariButton()
        let drop = try #require(session.frontOnlyDrop(of: button, onto: functionKeys))
        #expect(drop.app == "Safari")
        #expect(drop.note == "Not on the Default group: works only with Safari in front")
    }

    // Input: a custom button, which works with no app in front, dropped onto the chosen Default Group.
    // Expected: no refusal. Why: a button that works from anywhere may go on any group, the Default Group
    // included.
    @Test("a button that works from anywhere may go on the Default group")
    func fromAnywhereButtonMayGoOnDefault() throws {
        let functionKeys = PrebuiltGroups.functionKeys.id
        let session = try Self.session { $0.mainView = functionKeys }
        #expect(session.frontOnlyDrop(of: EditFixtures.button("custom"), onto: functionKeys) == nil)
    }

    // Input: Chrome's key button dropped onto the media-keys group, which no use chooses, while the Default
    // Group is the function-keys group. Expected: no refusal. Why: only a group the bar shows for every app
    // with no app in front refuses a front-only button; any other group may hold one.
    @Test("a front-only button may go on a group that no use chooses")
    func frontOnlyButtonMayGoOnUnchosenGroup() throws {
        let session = try Self.session { $0.mainView = PrebuiltGroups.functionKeys.id }
        let button = try Self.chromeButton()
        #expect(session.frontOnlyDrop(of: button, onto: PrebuiltGroups.mediaKeys.id) == nil)
    }
}
