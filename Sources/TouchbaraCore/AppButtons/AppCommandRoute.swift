/// The route of an app command button: the row of the command table that a press runs. A route exists only
/// for a reference to a row that the table holds and offers, so a press reaches the command tool only through
/// such a row.
public struct AppCommandRoute: Equatable, Sendable {
    /// The row of the command table that the press runs. Touchbara owns every field of it.
    public let row: AppCommandRow

    /// The route of a bar action: the offered row that the action names, when the action is an app command.
    /// Nil for every other action, for an id that no row of `rows` holds, and for a row that is not offered.
    ///
    /// - Parameters:
    ///   - action: the action of a bar item.
    ///   - rows: the rows of the command table. The table is passed in, so a test can offer a row without
    ///     changing the shipped table.
    /// - Returns: the route of the action, or nil.
    public static func of(_ action: BarAction, in rows: [AppCommandRow]) -> AppCommandRoute? {
        guard case .appCommand(let button) = action,
            let row = rows.first(where: { $0.buttonID == button }),
            row.offered
        else {
            return nil
        }
        return AppCommandRoute(row: row)
    }
}
