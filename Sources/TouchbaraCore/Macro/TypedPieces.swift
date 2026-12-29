/// The cut of a typed text into the pieces that one keyboard event carries. The System layer posts the pieces, and this
/// rule decides where they fall, so the cut is tested without any key event.
public enum TypedPieces {
    /// The most UTF-16 units one piece carries: one keyboard event holds at most 20 units.
    public static let unitsPerPiece = 20

    /// Cuts `text` into pieces of at most `unitsPerPiece` UTF-16 units. The cut falls on a unicode scalar
    /// boundary, so a piece is text on its own and no scalar is cut in two. An empty text has no pieces.
    public static func cut(_ text: String) -> [[UInt16]] {
        var pieces: [[UInt16]] = []
        var piece: [UInt16] = []
        for scalar in text.unicodeScalars {
            let units = Array(scalar.utf16)
            if piece.count + units.count > unitsPerPiece {
                pieces.append(piece)
                piece = []
            }
            piece.append(contentsOf: units)
        }
        if !piece.isEmpty {
            pieces.append(piece)
        }
        return pieces
    }
}
