/// The preset icon list, one block per category in the order the popover shows them. Each row is the
/// SF Symbol name, the readable name and the search words. The System test checks that every name is an SF
/// Symbol on this Mac.
extension PresetIcons {
    /// Every preset icon, in the order the popover shows them.
    public static let all: [PresetIcon] =
        general + appsAndWindows + webAndTalk + files + timeAndCalendar
        + media + devices + toolsAndCode + arrowsAndActions + weatherAndPlaces

    /// One row of a block: the SF Symbol name, the readable name and the search words, in that order.
    private struct ListRow {
        let symbol: String
        let name: String
        let words: [String]

        init(_ symbol: String, _ name: String, _ words: [String]) {
            self.symbol = symbol
            self.name = name
            self.words = words
        }
    }

    private static let general = block(
        .general,
        [
            ListRow("star", "Star", ["favorite", "bookmark", "rating"]),
            ListRow("heart", "Heart", ["love", "like", "favorite"]),
            ListRow("flag", "Flag", ["mark", "milestone"]),
            ListRow("bell", "Bell", ["alert", "notify", "reminder"]),
            ListRow("tag", "Tag", ["label", "price"]),
            ListRow("bolt", "Bolt", ["power", "fast", "energy"]),
            ListRow("sparkles", "Sparkles", ["magic", "new", "shine"]),
            ListRow("checkmark", "Check", ["done", "ok", "complete"]),
            ListRow("xmark", "Close", ["cancel", "stop", "dismiss"]),
            ListRow("plus", "Plus", ["add", "new", "create"]),
            ListRow("minus", "Minus", ["remove", "less", "subtract"]),
            ListRow("exclamationmark.triangle", "Warning", ["caution", "alert", "danger"]),
            ListRow("questionmark.circle", "Help", ["question", "faq", "info"]),
            ListRow("lightbulb", "Idea", ["light", "tip", "hint"]),
            ListRow("hand.thumbsup", "Thumbs up", ["approve", "like", "good"]),
            ListRow("pin", "Pin", ["fixed", "mark", "keep"]),
            ListRow("lock", "Lock", ["secure", "private", "password"])
        ])

    private static let appsAndWindows = block(
        .appsAndWindows,
        [
            ListRow("macwindow", "Window", ["screen", "frame", "app"]),
            ListRow("rectangle.on.rectangle", "Stacked windows", ["overlap", "layers"]),
            ListRow("rectangle.split.2x1", "Split view", ["panes", "two", "side"]),
            ListRow("rectangle.split.3x1", "Three panes", ["columns", "layout", "three"]),
            ListRow("sidebar.left", "Sidebar", ["panel", "navigation", "list"]),
            ListRow("dock.rectangle", "Dock", ["launcher", "bar", "apps"]),
            ListRow("app", "App", ["application", "program"]),
            ListRow("square.grid.2x2", "Apps grid", ["launchpad", "grid", "layout"]),
            ListRow("square.grid.3x3", "Grid", ["tiles", "layout", "mosaic"]),
            ListRow("rectangle.3.group", "Group", ["layers", "stack", "collection"]),
            ListRow("menubar.rectangle", "Menu bar", ["top", "status"]),
            ListRow("switch.2", "Controls", ["sliders", "adjust", "toggles"]),
            ListRow("command.square", "Shortcut", ["keys", "keyboard", "command"]),
            ListRow("arrow.up.left.and.arrow.down.right", "Full screen", ["expand", "maximize", "resize"]),
            ListRow("square.stack", "Stack", ["layers", "pile"]),
            ListRow("rectangle.lefthalf.filled", "Left half", ["snap", "tile", "window"]),
            ListRow("rectangle.righthalf.filled", "Right half", ["snap", "tile", "window"])
        ])

    private static let webAndTalk = block(
        .webAndTalk,
        [
            ListRow("globe", "Globe", ["web", "world", "internet", "website"]),
            ListRow("network", "Network", ["connection", "internet", "server"]),
            ListRow("safari", "Safari", ["browser", "web"]),
            ListRow("link", "Link", ["url", "hyperlink", "address"]),
            ListRow("envelope", "Mail", ["email", "letter", "message"]),
            ListRow("message", "Message", ["text", "chat", "sms"]),
            ListRow("bubble.left", "Comment", ["chat", "speech"]),
            ListRow("bubble.left.and.bubble.right", "Conversation", ["talk", "chat", "discuss"]),
            ListRow("phone", "Phone", ["call", "telephone"]),
            ListRow("video", "Video call", ["facetime", "camera", "meeting"]),
            ListRow("mic", "Microphone", ["voice", "record", "audio"]),
            ListRow("person", "Person", ["user", "contact", "profile"]),
            ListRow("person.2", "People", ["team", "group", "users"]),
            ListRow("person.crop.circle", "Account", ["avatar", "profile", "user"]),
            ListRow("wifi", "Wireless", ["wifi", "internet", "network"]),
            ListRow("paperplane", "Send", ["share", "submit", "message"]),
            ListRow("at", "Mention", ["handle", "email"])
        ])

    private static let files = block(
        .files,
        [
            ListRow("doc", "Document", ["file", "page"]),
            ListRow("doc.text", "Text document", ["note", "writing"]),
            ListRow("doc.richtext", "Rich text", ["formatted", "styled"]),
            ListRow("folder", "Folder", ["directory", "files"]),
            ListRow("folder.badge.plus", "New folder", ["add", "create"]),
            ListRow("tray", "Inbox", ["drafts", "incoming"]),
            ListRow("archivebox", "Archive", ["box", "storage", "backup"]),
            ListRow("externaldrive", "Drive", ["disk", "storage", "usb"]),
            ListRow("doc.zipper", "Zip file", ["compress", "archive"]),
            ListRow("paperclip", "Attachment", ["attach", "clip"]),
            ListRow("note.text", "Note", ["notes", "list"]),
            ListRow("list.bullet", "List", ["items", "bullets"]),
            ListRow("square.and.arrow.down", "Download", ["save", "get", "fetch"]),
            ListRow("square.and.arrow.up", "Upload", ["share", "send", "export"]),
            ListRow("trash", "Trash", ["delete", "bin", "remove"]),
            ListRow("doc.on.doc", "Copy", ["duplicate", "clone"]),
            ListRow("scissors", "Cut", ["snip", "clip"])
        ])

    private static let timeAndCalendar = block(
        .timeAndCalendar,
        [
            ListRow("clock", "Clock", ["time", "hour", "watch"]),
            ListRow("clock.arrow.circlepath", "History", ["recent", "past"]),
            ListRow("timer", "Timer", ["countdown", "duration"]),
            ListRow("stopwatch", "Stopwatch", ["timing", "race", "laps"]),
            ListRow("alarm", "Alarm", ["wake", "reminder"]),
            ListRow("hourglass", "Hourglass", ["wait", "pending"]),
            ListRow("calendar", "Calendar", ["date", "schedule", "day"]),
            ListRow("calendar.badge.clock", "Calendar time", ["appointment", "schedule"]),
            ListRow("calendar.badge.plus", "Add event", ["new", "create", "schedule"]),
            ListRow("sunrise", "Sunrise", ["morning", "dawn"]),
            ListRow("sunset", "Sunset", ["evening", "dusk"]),
            ListRow("moon", "Night", ["dark", "sleep"]),
            ListRow("moon.zzz", "Sleep", ["rest", "nap"]),
            ListRow("deskclock", "Desk clock", ["clock", "alarm"]),
            ListRow("timelapse", "Timelapse", ["progress", "time"]),
            ListRow("repeat", "Repeat", ["loop", "recurring", "again"]),
            ListRow("hare", "Fast", ["quick", "speed", "rabbit"])
        ])

    private static let media = block(
        .media,
        [
            ListRow("play.circle", "Play", ["start", "resume"]),
            ListRow("pause", "Pause", ["hold", "wait"]),
            ListRow("playpause", "Play pause", ["toggle", "media"]),
            ListRow("stop", "Stop", ["end", "halt"]),
            ListRow("forward", "Skip forward", ["next", "fast"]),
            ListRow("backward", "Skip back", ["previous", "rewind"]),
            ListRow("forward.end", "Next track", ["next", "skip"]),
            ListRow("backward.end", "Previous track", ["previous", "back"]),
            ListRow("shuffle", "Shuffle", ["random", "mix"]),
            ListRow("repeat.1", "Repeat one", ["loop", "once"]),
            ListRow("music.note", "Music", ["song", "audio", "note"]),
            ListRow("music.note.list", "Playlist", ["songs", "queue"]),
            ListRow("headphones", "Headphones", ["listen", "audio"]),
            ListRow("speaker.wave.2", "Volume", ["sound", "loud", "audio"]),
            ListRow("speaker.slash", "Mute", ["silence", "quiet", "sound"]),
            ListRow("film", "Film", ["movie", "video", "clip"]),
            ListRow("photo", "Photo", ["picture", "image"])
        ])

    private static let devices = block(
        .devices,
        [
            ListRow("laptopcomputer", "Laptop", ["mac", "computer", "notebook"]),
            ListRow("desktopcomputer", "Desktop", ["computer", "monitor"]),
            ListRow("display", "Display", ["monitor", "screen", "external"]),
            ListRow("iphone", "iPhone", ["phone", "mobile"]),
            ListRow("ipad", "iPad", ["tablet", "mobile"]),
            ListRow("applewatch", "Watch", ["wearable", "smartwatch"]),
            ListRow("keyboard", "Keyboard", ["typing", "keys"]),
            ListRow("printer", "Printer", ["print", "paper"]),
            ListRow("computermouse", "Mouse", ["pointer", "click"]),
            ListRow("cpu", "Processor", ["chip", "hardware"]),
            ListRow("memorychip", "Memory", ["ram", "chip"]),
            ListRow("opticaldisc", "Disc", ["cd", "dvd", "optical"]),
            ListRow("battery.100", "Battery", ["power", "charge"]),
            ListRow("hifispeaker", "Speaker", ["audio", "sound", "music"]),
            ListRow("dot.radiowaves.left.and.right", "Wireless signal", ["wireless", "connect", "bluetooth"]),
            ListRow("airpods", "AirPods", ["earbuds", "audio"]),
            ListRow("gamecontroller", "Game controller", ["games", "joystick"]),
            ListRow("camera", "Camera", ["photo", "picture"])
        ])

    private static let toolsAndCode = block(
        .toolsAndCode,
        [
            ListRow("wrench", "Wrench", ["fix", "repair", "settings"]),
            ListRow("wrench.and.screwdriver", "Tools", ["fix", "build", "repair"]),
            ListRow("hammer", "Hammer", ["build", "make"]),
            ListRow("screwdriver", "Screwdriver", ["tool", "fix"]),
            ListRow("gearshape", "Settings", ["gear", "preferences", "options"]),
            ListRow("gear", "Gear", ["cog", "settings", "options"]),
            ListRow("terminal", "Terminal", ["shell", "console", "prompt"]),
            ListRow("chevron.left.forwardslash.chevron.right", "Code", ["programming", "source", "develop"]),
            ListRow("curlybraces", "Braces", ["code", "json", "brackets"]),
            ListRow("command", "Command", ["cmd", "keys", "shortcut"]),
            ListRow("option", "Option", ["alt", "key", "modifier"]),
            ListRow("ladybug", "Bug", ["debug", "error", "insect"]),
            ListRow("testtube.2", "Test", ["lab", "experiment", "trial"]),
            ListRow("function", "Function", ["math", "formula", "code"]),
            ListRow("eyedropper", "Eyedropper", ["colour", "sample", "pick"]),
            ListRow("paintbrush", "Paint", ["brush", "draw", "design"]),
            ListRow("puzzlepiece", "Plugin", ["extension", "puzzle", "addon"])
        ])

    private static let arrowsAndActions = block(
        .arrowsAndActions,
        [
            ListRow("arrow.right", "Right", ["forward", "next", "direction"]),
            ListRow("arrow.left", "Left", ["back", "previous", "direction"]),
            ListRow("arrow.up", "Up", ["above", "top", "direction"]),
            ListRow("arrow.down", "Down", ["below", "bottom", "direction"]),
            ListRow("arrow.clockwise", "Refresh", ["reload", "sync", "redo"]),
            ListRow("arrow.counterclockwise", "Undo", ["revert", "back"]),
            ListRow("arrow.uturn.left", "Reply", ["back", "return", "answer"]),
            ListRow("arrow.uturn.right", "Redirect", ["forward", "reroute", "share"]),
            ListRow("arrow.triangle.2.circlepath", "Sync", ["update", "cycle", "refresh"]),
            ListRow("arrow.up.right.square", "Open externally", ["launch", "link", "window"]),
            ListRow("arrow.left.arrow.right", "Swap", ["exchange", "both", "ways"]),
            ListRow("arrow.up.arrow.down", "Sort", ["order", "reorder", "change"]),
            ListRow("arrow.down.to.line", "Import", ["download", "get", "fetch"]),
            ListRow("arrow.up.to.line", "Export", ["upload", "submit", "out"]),
            ListRow("return", "Return", ["enter", "confirm", "newline"]),
            ListRow("delete.left", "Delete", ["backspace", "erase", "remove"]),
            ListRow("hand.tap", "Tap", ["press", "touch", "click"])
        ])

    private static let weatherAndPlaces = block(
        .weatherAndPlaces,
        [
            ListRow("sun.max", "Sun", ["sunny", "weather", "day"]),
            ListRow("cloud", "Cloud", ["weather", "sky", "overcast"]),
            ListRow("cloud.rain", "Rain", ["weather", "wet", "storm"]),
            ListRow("cloud.bolt", "Storm", ["lightning", "thunder", "weather"]),
            ListRow("cloud.sun", "Partly cloudy", ["weather", "sun"]),
            ListRow("snowflake", "Snow", ["winter", "cold", "weather"]),
            ListRow("wind", "Wind", ["breeze", "air", "weather"]),
            ListRow("thermometer", "Temperature", ["heat", "cold", "weather"]),
            ListRow("umbrella", "Umbrella", ["rain", "cover", "weather"]),
            ListRow("drop", "Drop", ["water", "liquid", "rain"]),
            ListRow("map", "Map", ["maps", "navigate", "route"]),
            ListRow("mappin", "Location", ["place", "pin", "map"]),
            ListRow("house", "Home", ["house", "residence"]),
            ListRow("building.2", "Office", ["building", "work", "city"]),
            ListRow("airplane", "Flight", ["travel", "plane", "trip"]),
            ListRow("car", "Car", ["drive", "travel", "road"]),
            ListRow("leaf", "Leaf", ["nature", "plant", "green"]),
            ListRow("cup.and.saucer", "Coffee", ["café", "cafe", "tea", "drink"])
        ])

    /// The icons of one category, from its rows.
    private static func block(_ category: PresetIconCategory, _ rows: [ListRow]) -> [PresetIcon] {
        rows.map { row in
            PresetIcon(symbol: row.symbol, name: row.name, words: row.words, category: category)
        }
    }
}
