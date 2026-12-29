import CoreGraphics

/// A width is written as a plain number of points (fixed), or as `{"minimum":120,"preferred":240}` (flexible).
extension ItemWidth: Codable {
    private enum Keys: String, CodingKey {
        case minimum
        case preferred
    }

    public init(from decoder: Decoder) throws {
        if let points = Self.plainNumber(from: decoder) {
            guard points >= 0 else {
                let message = "width must not be negative, got \(points)"
                throw CodingHelpers.corrupted(message, path: decoder.codingPath)
            }
            self = .fixed(points)
        } else {
            self = try Self.flexibleWidth(from: decoder)
        }
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .fixed(let points):
            var single = encoder.singleValueContainer()
            try single.encode(points)
        case .flexible(let minimum, let preferred):
            var keyed = encoder.container(keyedBy: Keys.self)
            try keyed.encode(minimum, forKey: .minimum)
            try keyed.encode(preferred, forKey: .preferred)
        }
    }

    /// The width as a plain number, or nil when the value is not a number. A nil result only means
    /// "try the object form next"; that form reports its own error if it is wrong too.
    private static func plainNumber(from decoder: Decoder) -> CGFloat? {
        do {
            return try decoder.singleValueContainer().decode(CGFloat.self)
        } catch {
            return nil
        }
    }

    private static func flexibleWidth(from decoder: Decoder) throws -> ItemWidth {
        let keyed: KeyedDecodingContainer<Keys>
        do {
            keyed = try decoder.container(keyedBy: Keys.self)
        } catch {
            let message = "width must be a number of points or an object with minimum and preferred"
            throw CodingHelpers.corrupted(
                "\(message): \(CodingHelpers.message(for: error))",
                path: decoder.codingPath)
        }
        let minimum = try keyed.decode(CGFloat.self, forKey: .minimum)
        let preferred = try keyed.decode(CGFloat.self, forKey: .preferred)
        guard minimum >= 0, minimum <= preferred else {
            let message = "width minimum must be 0 or more and no more than preferred"
            throw CodingHelpers.corrupted(message, path: decoder.codingPath)
        }
        return .flexible(minimum: minimum, preferred: preferred)
    }
}
