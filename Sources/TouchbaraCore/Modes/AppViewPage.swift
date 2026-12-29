/// The page an app view shows. The More button of the view turns it to the next page, and the page goes back to the
/// first one whenever the view on screen changes: to another view, or to the same app view of another app. Pure: the
/// caller names the view on screen, and `AppViewFit.fit` wraps the page into the pages the view has, so no page count
/// is kept here.
public struct AppViewPage: Equatable, Sendable {
    /// The page on screen, counted from 0. It may be past the last page of the view, which `AppViewFit.fit` wraps.
    public private(set) var page = 0
    /// The view on screen that the page belongs to, or nil before a view was named.
    private var shownView: ViewKey?

    /// Starts with no view named, on the first page.
    public init() {}

    /// Names the view on screen. The page is kept while the view stays the same, and goes back to the first page when
    /// the view is another one, so a page turned on one view never carries over to the next.
    public mutating func show(_ view: ViewKey) {
        guard view != shownView else { return }
        shownView = view
        page = 0
    }

    /// The More button of the view was pressed: the next page.
    public mutating func turn() {
        page += 1
    }
}
