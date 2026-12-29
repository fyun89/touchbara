import Foundation
import Testing

@testable import TouchbaraCore

/// The Hidden list as the Functions tab builds it: its sections, its rows, what each row says, and which
/// installed apps it lists.
@Suite("Hidden list sections and rows")
struct HiddenListTests {
    /// The keys and controls of the media-keys group, in the order the inventory offers them.
    private static let mediaIDs = ["previous", "play", "next", "volume", "mute", "keep-awake"]

    /// Input: the default config on the function-keys group. Expected: three sections, Spacers, Keyboard and
    /// Apps, with the three spacers, the six keys and controls in inventory order, and Calc and Safari under
    /// Apps. Expected also: the spacers read "Always", the controls read their kind, and the two apps say
    /// what they open. Why: this is the list a user sees before any app is added, and Custom is not drawn,
    /// since no entry is custom.
    @Test("the default config lists spacers, keys and built-in apps, and draws no empty heading")
    func defaultConfigListsItsSections() throws {
        let hidden = try HiddenFixtures.list()
        #expect(hidden.sections.map(\.section) == [.spacers, .keyboard, .apps])
        #expect(
            hidden.sections.map { $0.rows.map(\.id) } == [
                SpacerVariant.allCases.map(\.id), Self.mediaIDs, ["calculator", "safari"]
            ])
        #expect(hidden.rows.prefix(3).allSatisfy { $0.detail == "Always" })
        #expect(hidden.rows.first { $0.id == "mute" }?.detail == "Toggle")
        #expect(hidden.rows.first { $0.id == "volume" }?.detail == "Slider")
        #expect(hidden.rows.first { $0.id == "previous" }?.detail == "Button")
        #expect(hidden.rows.first { $0.id == "calculator" }?.title == "Calc")
        #expect(hidden.rows.first { $0.id == "calculator" }?.detail == "Opens Calculator")
        #expect(hidden.rows.first { $0.id == "safari" }?.detail == "Opens Safari")
        #expect(hidden.showsNoMatch == false)
    }

    /// Input: three unused entries after the media keys, a website button, a typed-text button and a group
    /// switch. Expected: a Custom section that holds those three in that order. Why: Custom is drawn in
    /// today's inventory order, so a user's unused buttons stay where the popup has always put them.
    @Test("custom entries keep their inventory order under Custom")
    func customRowsKeepTheirInventoryOrder() throws {
        let unused = [
            BarItem(
                id: "button-github", kind: .button(.openURL(URL(string: "https://github.com")!)),
                title: "GitHub"),
            BarItem(id: "button-typed", kind: .button(.typeText("Approve")), title: "Approve"),
            BarItem(id: "button-coding", kind: .button(.switchGroup(GroupID("coding")!)), title: "Coding")
        ]
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: unused)
        let hidden = try HiddenFixtures.list(config)
        #expect(hidden.sections.map(\.section) == [.spacers, .keyboard, .custom, .apps])
        let custom = hidden.sections.first { $0.section == .custom }
        #expect(custom?.rows.map(\.id) == ["button-github", "button-typed", "button-coding"])
    }

    /// Input: three unused app buttons titled "zoom", "Zed" and "Ärger", added to the built-in Calc and
    /// Safari. Expected: Apps reads Ärger, Calc, Safari, Zed, zoom. Why: Apps is one A to Z list, localized
    /// and blind to case and accents, so "zoom" follows "Zed" and "Ärger" sorts with the A's.
    @Test("apps are one A to Z list, localized, blind to case and accents")
    func appsAreSortedAToZ() throws {
        let unused = [
            HiddenFixtures.appItem("button-zoom", title: "zoom", path: "/Applications/zoom.app"),
            HiddenFixtures.appItem("button-zed", title: "Zed", path: "/Applications/Zed.app"),
            HiddenFixtures.appItem("button-arger", title: "Ärger", path: "/Applications/Ärger.app")
        ]
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: unused)
        let hidden = try HiddenFixtures.list(config)
        let apps = hidden.sections.first { $0.section == .apps }
        #expect(apps?.rows.map(\.title) == ["Ärger", "Calc", "Safari", "Zed", "zoom"])
    }

    /// Input: four installed apps, two of which the list already offers as built-ins (Safari and Calculator,
    /// each matched by its bundle id). Expected: Apps reads Calc, Google Chrome, Safari, Slack. The two
    /// installed rows carry "installed:" ids, say "Opens" their name, point at their folder, and come from
    /// the installed source. Expected also: every row id in the list is unique. Why: installed apps join Apps
    /// one row each, and an app the list already offers is left out, so Safari and Calc are not listed twice.
    @Test("installed apps join Apps once each, and the ones already offered are left out")
    func installedAppsJoinAppsOnce() throws {
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let slack = HiddenFixtures.app(
            "Slack", at: "/Applications/Slack.app", bundle: "com.tinyspeck.slackmacgap")
        let safari = HiddenFixtures.app("Safari", at: "/Applications/Safari.app", bundle: "com.apple.Safari")
        let calculator = HiddenFixtures.app(
            "Calculator", at: "/System/Applications/Calculator.app", bundle: "com.apple.calculator")
        let bundles = [
            "/Applications/Safari.app": "com.apple.Safari",
            "/System/Applications/Calculator.app": "com.apple.calculator"
        ]
        let hidden = try HiddenFixtures.list(installed: [chrome, slack, safari, calculator], bundles: bundles)
        let rows = hidden.sections.first { $0.section == .apps }?.rows ?? []
        #expect(
            rows.map(\.id) == [
                "calculator", "installed:com.google.Chrome", "safari", "installed:com.tinyspeck.slackmacgap"
            ])
        #expect(rows[1].detail == "Opens Google Chrome")
        #expect(rows[1].appPath == "/Applications/Google Chrome.app")
        #expect(rows[1].section == .apps)
        #expect(rows[1].source == .installed(chrome))
        #expect(Set(hidden.rows.map(\.id)).count == hidden.rows.count)
    }

    /// Input: Safari installed at "/Volumes/Data/Safari.app" with the bundle id com.apple.Safari, while the
    /// built-in Safari at "/Applications/Safari.app" has that same bundle id. Expected: the installed Safari
    /// is left out, since the bundle id is known on both sides. Why: a copy of an app at another path is
    /// still the same app, so it is not listed twice.
    @Test("an installed app is left out when the same bundle id is offered at another path")
    func sameBundleIDAtAnotherPathIsLeftOut() throws {
        let copy = HiddenFixtures.app("Safari", at: "/Volumes/Data/Safari.app", bundle: "com.apple.Safari")
        let hidden = try HiddenFixtures.list(
            installed: [copy], bundles: ["/Applications/Safari.app": "com.apple.Safari"])
        let ids = hidden.sections.first { $0.section == .apps }?.rows.map(\.id)
        #expect(ids == ["calculator", "safari"])
    }

    /// Input: an offered Google Chrome button at "/Applications/Google Chrome.app" whose bundle id is
    /// unknown, and two installed apps: Chrome at the same path with no bundle id, and Notes at another path
    /// with no bundle id. Expected: Chrome is listed once, as the offered button, and Notes is listed. Why:
    /// when a bundle id is not known on both sides, the same resolved path is what makes two entries one app.
    @Test("an installed app with no bundle id is left out by its path when an offer opens that path")
    func unknownBundleIDsCompareByPath() throws {
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            unused: [
                HiddenFixtures.appItem(
                    "button-chrome", title: "Google Chrome", path: "/Applications/Google Chrome.app")
            ])
        let chrome = HiddenFixtures.app("Google Chrome", at: "/Applications/Google Chrome.app", bundle: nil)
        let notes = HiddenFixtures.app("Notes", at: "/Users/me/Applications/Notes.app", bundle: nil)
        let hidden = try HiddenFixtures.list(config, installed: [chrome, notes])
        let ids = hidden.sections.first { $0.section == .apps }?.rows.map(\.id)
        #expect(
            ids == ["calculator", "button-chrome", "installed:/Users/me/Applications/Notes.app", "safari"])
    }

    /// Input: a Google Chrome button on the shown group at 44 points, not the 100 of the offered rows, and
    /// Chrome installed. Expected: no installed Chrome row, and the Apps rows are the two built-ins. Why: an
    /// app the shown group already opens is left out whatever width its button has, so
    /// Chrome is not offered twice.
    @Test("an installed app that the shown group already opens has no row")
    func shownAppLeavesItsInstalledRowOut() throws {
        let shownButton = BarItem(
            id: "button-chrome",
            kind: .button(.openURL(URL(fileURLWithPath: "/Applications/Google Chrome.app"))),
            title: "Google Chrome", width: .fixed(WidthUnits.width(units: 2)))
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items + [shownButton])
        let chrome = HiddenFixtures.app(
            "Google Chrome", at: "/Applications/Google Chrome.app", bundle: "com.google.Chrome")
        let hidden = try HiddenFixtures.list(config, installed: [chrome])
        let ids = hidden.sections.first { $0.section == .apps }?.rows.map(\.id)
        #expect(ids == ["calculator", "safari"])
    }

    /// Input: two apps named "Notes", one in /Applications with the bundle id com.apple.Notes and one in the
    /// user's Applications with com.example.notes. Expected: both are listed, with two different row ids.
    /// Why: two different apps with one name are both listed, and the folder path in the
    /// tooltip tells them apart.
    @Test("two different apps with one name are both listed")
    func twoAppsWithOneNameAreBothListed() throws {
        let first = HiddenFixtures.app("Notes", at: "/Applications/Notes.app", bundle: "com.apple.Notes")
        let second = HiddenFixtures.app(
            "Notes", at: "/Users/me/Applications/Notes.app", bundle: "com.example.notes")
        let hidden = try HiddenFixtures.list(installed: [first, second])
        let notes = hidden.rows.filter { $0.title == "Notes" }
        #expect(notes.map(\.id) == ["installed:com.apple.Notes", "installed:com.example.notes"])
    }

    /// Input: Touchbara's own app among the installed apps, with its bundle id given as the owner, and Slack.
    /// Expected: only Slack is listed among the installed apps. Why: Touchbara is not an app
    /// the user adds to the bar.
    @Test("Touchbara's own app is dropped from the installed apps")
    func ownBundleIDIsDropped() throws {
        let own = HiddenFixtures.app(
            "Touchbara", at: "/Applications/Touchbara.app", bundle: "com.example.touchbara")
        let slack = HiddenFixtures.app(
            "Slack", at: "/Applications/Slack.app", bundle: "com.tinyspeck.slackmacgap")
        let hidden = try HiddenFixtures.list(installed: [own, slack], owner: "com.example.touchbara")
        let installed = hidden.rows.filter { $0.id.hasPrefix(InstalledAppEntry.rowIDPrefix) }
        #expect(installed.map(\.id) == ["installed:com.tinyspeck.slackmacgap"])
    }

    /// Input: two entries with the bundle id com.example.x, one in /Applications and one in the user's
    /// Applications. Expected: one row, the first copy in folder order. Why: the first copy of a bundle id
    /// wins, and the others are left out.
    @Test("the first copy of a bundle id wins, and a later copy is left out")
    func aSecondCopyOfABundleIDIsLeftOut() throws {
        let first = HiddenFixtures.app("X", at: "/Applications/X.app", bundle: "com.example.x")
        let second = HiddenFixtures.app("X", at: "/Users/me/Applications/X.app", bundle: "com.example.x")
        let hidden = try HiddenFixtures.list(installed: [first, second])
        let rows = hidden.rows.filter { $0.id == "installed:com.example.x" }
        #expect(rows.map(\.source) == [.installed(first)])
    }

    /// Input: two entries at one path with no bundle id. Expected: one row. Why: without a bundle id the path is the
    /// only identity an app has, so the same path listed twice (through a link, say) is one app.
    @Test("two entries at one path with no bundle id are one app")
    func aSecondEntryAtTheSamePathIsLeftOut() throws {
        let first = HiddenFixtures.app("N", at: "/Applications/N.app", bundle: nil)
        let second = HiddenFixtures.app("N", at: "/Applications/N.app", bundle: nil)
        let hidden = try HiddenFixtures.list(installed: [first, second])
        #expect(hidden.rows.filter { $0.title == "N" }.count == 1)
    }

    /// Input: an unused app button whose id is "installed:com.example.clash", and an installed app with the
    /// bundle id com.example.clash, which would give it the same row id. Expected: one row with that id, the
    /// inventory entry, and the installed app is not listed. Why: a row id is the key of its row, so an
    /// installed row never takes the id of an entry the list already draws.
    @Test("an installed row never takes the id of an entry the list already draws")
    func installedRowIDNeverClashesWithAnItemID() throws {
        let clash = HiddenFixtures.appItem(
            "installed:com.example.clash", title: "Clash Tool", path: "/Applications/Clash Tool.app")
        let config = EditFixtures.config(functionKeys: PrebuiltGroups.functionKeys.items, unused: [clash])
        let app = HiddenFixtures.app(
            "Clash", at: "/Users/me/Applications/Clash.app", bundle: "com.example.clash")
        let session = try EditFixtures.session(config, width: 1200)
        // The index is looked up in the session's own inventory, since the offers before the unused entry are many.
        let index = try #require(
            session.inventory.firstIndex(where: { $0.id == "installed:com.example.clash" }))
        let hidden = try HiddenFixtures.list(config, installed: [app])
        let rows = hidden.rows.filter { $0.id == "installed:com.example.clash" }
        #expect(rows.map(\.source) == [.inventory(index: index)])
    }

    /// Input: the built-in Calculator's path listed as missing, and an installed app at a path also listed as
    /// missing. Expected: Calc reads "App not found", the installed app reads "App not found", and Safari,
    /// which is there, reads "Opens Safari". Why: an app whose path is gone says so in its detail, for
    /// built-ins and installed apps alike.
    @Test("an app whose path is missing reads App not found, and one that is there reads Opens")
    func missingAppsReadAppNotFound() throws {
        let notes = HiddenFixtures.app("Notes", at: "/Users/me/Applications/Notes.app", bundle: nil)
        let missing: Set<String> = [
            "/System/Applications/Calculator.app", "/Users/me/Applications/Notes.app"
        ]
        let hidden = try HiddenFixtures.list(installed: [notes], missing: missing)
        #expect(hidden.rows.first { $0.id == "calculator" }?.detail == "App not found")
        #expect(
            hidden.rows.first { $0.id == "installed:/Users/me/Applications/Notes.app" }?.detail
                == "App not found")
        #expect(hidden.rows.first { $0.id == "safari" }?.detail == "Opens Safari")
    }

    /// Input: the default list searched for "calc", which draws Calc alone. Expected: its source is the inventory
    /// index it has in the whole list, 10, not its place among the drawn rows. Why: a Hidden drag carries the
    /// inventory index, and a search must not change which entry a drag means.
    @Test("an inventory row keeps its inventory index while the list is searched")
    func inventoryIndexHoldsUnderSearch() throws {
        let hidden = try HiddenFixtures.list(query: "calc")
        #expect(hidden.rows.map(\.id) == ["calculator"])
        #expect(hidden.rows.map(\.source) == [.inventory(index: 10)])
    }

    /// Input: an offered Google Chrome button that opens the link "/Applications/Google Chrome.app", whose
    /// bundle id is unknown, and Chrome installed at "/Volumes/Data/Google Chrome.app" with no bundle id. The
    /// path key maps the link to the real path, as the Functions tab's key does for a link on disk. Expected:
    /// Chrome is listed once, as the offered button, and the installed Chrome is left out. Why: when the
    /// bundle id is not known on both sides, a link and the app it points to are one app, so an app an offer
    /// opens through a link is not listed twice.
    @Test("an installed app with no bundle id is left out when an offer opens it through a link")
    func linkedOfferLeavesItsInstalledAppOut() throws {
        let link = "/Applications/Google Chrome.app"
        let real = "/Volumes/Data/Google Chrome.app"
        let config = EditFixtures.config(
            functionKeys: PrebuiltGroups.functionKeys.items,
            unused: [HiddenFixtures.appItem("button-chrome", title: "Google Chrome", path: link)])
        let session = try EditFixtures.session(config, width: 1200)
        let chrome = HiddenFixtures.app("Google Chrome", at: real, bundle: nil)
        let hidden = HiddenList(
            session: session, installed: [chrome], ownBundleID: nil, missingPaths: [],
            bundleIDOfApp: { _ in nil }, pathKey: { $0 == link ? real : $0 },
            appCommandKeyAnswer: { _ in .shippedDefault }, query: "")
        let ids = hidden.sections.first { $0.section == .apps }?.rows.map(\.id)
        #expect(ids == ["calculator", "button-chrome", "safari"])
    }
}
