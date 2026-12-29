/// The limits on groups, in one place. The reader, the writer and the messages all use these numbers.
public enum GroupLimits {
    /// The number of groups a config holds: 1 to 16.
    public static let countRange: ClosedRange<Int> = 1...16

    /// The digits that take a Command key to choose a group: Command-1 to Command-9, in the status menu and on the
    /// group tabs. A group past the ninth has no Command key, and the list still shows it.
    public static let commandKeyRange: ClosedRange<Int> = 1...9

    /// The length of a group name after trimming, in characters: 1 to 24.
    public static let nameLengthRange: ClosedRange<Int> = 1...24
}
