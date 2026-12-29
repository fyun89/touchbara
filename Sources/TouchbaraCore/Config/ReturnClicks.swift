/// The `bar.returnClicks` setting: what the return key does on the bar. The raw values are the words the
/// config file uses: `off`, `1`, `2` or `timer`.
public enum ReturnClicks: String, Sendable {
    case off = "off"
    case one = "1"
    case two = "2"
    case timer = "timer"
}
