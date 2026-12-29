/// One refresh of the bar's stored view list, given the list the bar holds and the fresh list the config and the
/// app in front give now.
///
/// The list to store is always the fresh one, so its app key follows the app in front, even when the two lists are
/// equal. Two apps with no preset give equal lists with different keys. The view state moves only when the list
/// itself changed: `BarViews.==` leaves the key out, so an equal list moves nothing.
public struct ViewListRefresh: Equatable, Sendable {
    /// The list the bar stores from now on: the fresh one.
    public let next: BarViews
    /// Whether the view state follows the refresh: true only when the fresh list differs from the stored one.
    public let movesViewState: Bool

    /// Refreshes `stored` with `fresh`.
    ///
    /// - Parameters:
    ///   - stored: the list the bar holds now.
    ///   - fresh: the list the config and the app in front give now.
    public init(stored: BarViews, fresh: BarViews) {
        next = fresh
        movesViewState = fresh != stored
    }
}
