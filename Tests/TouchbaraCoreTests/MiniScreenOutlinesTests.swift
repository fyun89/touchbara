import CoreGraphics
import Testing

@testable import TouchbaraCore

@Suite("Mini screen outlines")
struct MiniScreenOutlinesTests {
    /// The built-in display at the origin, 1024 by 768 points, on a 256 point map: one map point is four points.
    static let display = CGRect(x: 0, y: 0, width: 1024, height: 768)
    /// Regular apps by process id. Touchbara (999) is listed too, so only the own-process rule drops its windows.
    static let regularApps: [pid_t: String] = [
        100: "Safari", 200: "Terminal", 300: "Notes", 999: "Touchbara"
    ]
    /// Touchbara's own process.
    static let ownPID: pid_t = 999

    /// The test display on a 256 point map.
    static func projection() throws -> MiniScreenProjection {
        try #require(MiniScreenProjection(display: display, mapWidth: 256))
    }

    /// The outlines for `windows`, given front to back as the window list gives them.
    static func outlines(_ windows: [OnScreenWindow]) throws -> [MiniScreenOutline] {
        let projection = try Self.projection()
        return MiniScreenOutlines.build(
            windows: windows, regularApps: regularApps, ownPID: ownPID, projection: projection)
    }

    /// A window of process `pid` on layer 0 with the given screen bounds, and an optional window number.
    static func window(
        _ pid: pid_t, layer: Int = 0, left: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat,
        number: CGWindowID? = nil
    ) -> OnScreenWindow {
        OnScreenWindow(
            ownerPID: pid, layer: layer,
            bounds: CGRect(x: left, y: top, width: width, height: height),
            windowNumber: number)
    }

    /// The one outline of a single Safari window of the given screen size, at the origin.
    static func safariOutline(width: CGFloat, height: CGFloat) throws -> MiniScreenOutline {
        let outlines = try outlines([window(100, left: 0, top: 0, width: width, height: height)])
        return try #require(outlines.first)
    }

    @Test("only layer 0 windows become outlines, so a menu bar window and a floating panel are left out")
    func onlyLayerZeroWindowsBecomeOutlines() throws {
        // Input: a Safari window at layer 25 (the menu bar level), a Terminal window at layer 3 (a
        // floating panel), and a Notes window at layer 0, given front to back. Expected: one outline,
        // for Notes.
        let outlines = try Self.outlines([
            Self.window(100, layer: 25, left: 0, top: 0, width: 1024, height: 24),
            Self.window(200, layer: 3, left: 300, top: 300, width: 200, height: 100),
            Self.window(300, left: 0, top: 100, width: 200, height: 200)
        ])
        #expect(outlines.map(\.appName) == ["Notes"])
    }

    @Test("Touchbara's own windows are left out even though its process is in the regular-app list")
    func ownProcessIsLeftOut() throws {
        // Input: one layer 0 window of the own process (999), which the regular-app list also names.
        // Expected: no outlines, so the bar, the panel and the notch are never drawn on the map or chosen
        // as a target.
        let own = Self.window(Self.ownPID, left: 0, top: 0, width: 200, height: 100)
        #expect(try Self.outlines([own]).isEmpty)
    }

    @Test("a window whose process is not a regular app is left out")
    func processOutsideTheRegularAppsIsLeftOut() throws {
        // Input: one layer 0 window of process 555, which is not in the regular-app list. Expected: no
        // outlines.
        let stranger = Self.window(555, left: 0, top: 0, width: 200, height: 100)
        #expect(try Self.outlines([stranger]).isEmpty)
    }

    @Test("the part of a window beyond the built-in display is cut off before it is drawn")
    func boundsAreClippedToTheDisplay() throws {
        // Input: a Safari window at left 900 and 300 points wide, so 124 points of it lie on the display,
        // and a Terminal window at top -50 that is 100 points tall, so 50 points of it lie on the display.
        // Expected: Safari's frame at (225, 25) and 31 by 25 on the map, and Terminal's at (0, 0) and
        // 25 by 12.5, since the scale is 4.
        let outlines = try Self.outlines([
            Self.window(100, left: 900, top: 100, width: 300, height: 100),
            Self.window(200, left: 0, top: -50, width: 100, height: 100)
        ])
        let safari = outlines.first { $0.appName == "Safari" }
        let terminal = outlines.first { $0.appName == "Terminal" }
        #expect(safari?.frame == CGRect(x: 225, y: 25, width: 31, height: 25))
        #expect(terminal?.frame == CGRect(x: 0, y: 0, width: 25, height: 12.5))
    }

    @Test("a window with no part on the built-in display, or with no area, is dropped")
    func emptyResultsAreDropped() throws {
        // Input: a Safari window wholly on a display to the right of this one, and a Notes window with
        // zero width. Expected: no outlines.
        let outlines = try Self.outlines([
            Self.window(100, left: 1100, top: 100, width: 200, height: 100),
            Self.window(300, left: 100, top: 100, width: 0, height: 100)
        ])
        #expect(outlines.isEmpty)
    }

    @Test("outlines come back to front, so the front window is drawn last")
    func outlinesAreDrawnBackToFront() throws {
        // Input: Notes at the front (0, 0, 100 by 100) and Terminal behind it (100, 100, 100 by 100),
        // given front to back. Expected: Terminal first, then Notes.
        let outlines = try Self.outlines([
            Self.window(300, left: 0, top: 0, width: 100, height: 100),
            Self.window(200, left: 100, top: 100, width: 100, height: 100)
        ])
        #expect(outlines.map(\.appName) == ["Terminal", "Notes"])
    }

    @Test("the second window of an app is named '<name> window 2', counted front to back")
    func secondWindowOfAnAppIsNumbered() throws {
        // Input: two Safari windows given front to back. Expected: the front one named 'Safari window'
        // and the back one named 'Safari window 2'. Outlines come back to front, so the back one is
        // listed first.
        let outlines = try Self.outlines([
            Self.window(100, left: 0, top: 0, width: 80, height: 80),
            Self.window(100, left: 200, top: 0, width: 80, height: 80)
        ])
        #expect(outlines.map(\.name) == ["Safari window 2", "Safari window"])
    }

    @Test("a third window of the same app is named '<name> window 3'")
    func thirdWindowOfAnAppIsNumbered() throws {
        // Input: three Safari windows given front to back. Expected: back to front, 'Safari window 3',
        // 'Safari window 2' and 'Safari window'.
        let outlines = try Self.outlines([
            Self.window(100, left: 0, top: 0, width: 80, height: 80),
            Self.window(100, left: 100, top: 0, width: 80, height: 80),
            Self.window(100, left: 200, top: 0, width: 80, height: 80)
        ])
        let names = ["Safari window 3", "Safari window 2", "Safari window"]
        #expect(outlines.map(\.name) == names)
    }

    @Test("a window of the same app that is off the built-in display does not take a number")
    func offDisplayWindowDoesNotCountTowardTheNumber() throws {
        // Input: a Safari window on another display, in front, then a Safari window on the built-in
        // display. Expected: one outline named 'Safari window', because only windows drawn on the
        // built-in display are counted.
        let outlines = try Self.outlines([
            Self.window(100, left: 1100, top: 100, width: 200, height: 100),
            Self.window(100, left: 0, top: 0, width: 80, height: 80)
        ])
        #expect(outlines.map(\.name) == ["Safari window"])
    }

    @Test("an icon shows from 24 by 24 map points, and not when either side is smaller")
    func iconShowsFromTwentyFourByTwentyFour() throws {
        // Input: Safari windows of 96 by 96, 92 by 96 and 96 by 92 screen points, which are 24 by 24,
        // 23 by 24 and 24 by 23 map points. Expected: the icon shows only for the 24 by 24 outline.
        let square = try Self.safariOutline(width: 96, height: 96)
        let narrow = try Self.safariOutline(width: 92, height: 96)
        let short = try Self.safariOutline(width: 96, height: 92)
        #expect(square.showsIcon)
        #expect(!narrow.showsIcon)
        #expect(!short.showsIcon)
    }

    @Test("a name shows from 60 by 44 map points, and not when either side is smaller")
    func nameShowsFromSixtyByFortyFour() throws {
        // Input: Safari windows of 240 by 176, 236 by 176 and 240 by 172 screen points, which are 60 by
        // 44, 59 by 44 and 60 by 43 map points. Expected: the name shows only for the 60 by 44 outline.
        let fits = try Self.safariOutline(width: 240, height: 176)
        let narrow = try Self.safariOutline(width: 236, height: 176)
        let short = try Self.safariOutline(width: 240, height: 172)
        #expect(fits.showsName)
        #expect(!narrow.showsName)
        #expect(!short.showsName)
    }

    @Test("an outline keeps its window number and process, and a window with no number has none")
    func outlineKeepsItsWindowNumberAndProcess() throws {
        // Input: a Safari window numbered 42 and a Terminal window with no number. Expected: the Safari
        // outline has window number 42 and process 100, and the Terminal outline has no window number.
        let outlines = try Self.outlines([
            Self.window(100, left: 0, top: 0, width: 80, height: 80, number: 42),
            Self.window(200, left: 200, top: 0, width: 80, height: 80)
        ])
        let safari = outlines.first { $0.appName == "Safari" }
        let terminal = outlines.first { $0.appName == "Terminal" }
        #expect(safari?.windowNumber == 42)
        #expect(safari?.ownerPID == 100)
        #expect(terminal?.windowNumber == nil)
    }

    @Test("an outline's frame is the window's screen rectangle divided by the scale of four")
    func frameKeepsTheMapScale() throws {
        // Input: a Safari window at (400, 400), 200 points wide and 100 points tall. Expected: the map
        // frame (100, 100, 50, 25).
        let outlines = try Self.outlines([Self.window(100, left: 400, top: 400, width: 200, height: 100)])
        #expect(outlines.first?.frame == CGRect(x: 100, y: 100, width: 50, height: 25))
    }

    @Test("no windows give no outlines")
    func noWindowsGiveNoOutlines() throws {
        // Input: an empty window list. Expected: no outlines.
        #expect(try Self.outlines([]).isEmpty)
    }
}
