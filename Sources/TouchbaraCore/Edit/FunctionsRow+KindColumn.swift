/// The words a Functions row shows in its kind column, and the accessible label that names the row with them.
extension FunctionsRow {
    /// The text of the kind column: the row's detail, then the units of its width after a comma when the row has
    /// them, as "Button, 4 units". A row with no width text, such as a dropped row, the pinned group switch row or a
    /// Hidden row, shows its detail alone, since the bar draws none of those at the width the session uses.
    public var kindColumnText: String {
        guard let widthText else {
            return detail
        }
        return "\(detail), \(widthText)"
    }

    /// The accessible label of the row: its title, then the words of the kind column, so VoiceOver reads what the
    /// row shows.
    public var accessibleLabel: String {
        "\(title), \(kindColumnText)"
    }
}
