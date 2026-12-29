/// The resize edit of the edit draft: the width of one item, and nothing else.
///
/// A resize writes one width of one item of the shown group. The item keeps its id, kind, title, symbol, symbol colour
/// and image, the other groups and `unused` are never touched, and a refused resize leaves the draft as it was.
///
/// The width an item asks for, `ItemWidth.preferred`, is the one number both answers read. The layout drops
/// items by their minimum widths, so a width is judged by both of its ends: a width whose preferred and whose
/// minimum are both not larger than the width the item has now can hide nothing, so it is written whatever
/// the bar holds, even on a bar that is already overfull. A width with either end larger is written only when
/// no item the bar draws now is hidden, and the item itself stays drawn.
extension EditSession {
    /// The units the item `id` takes on the edit grid, read back from the width the item asks for, or nil when the
    /// shown group holds no item with that id. An Auto item answers the units of its kind's default width, and a
    /// hand-set width answers the units it really is, even outside its kind's range. The ids the bar draws itself,
    /// `group-switch` and `pin`, are not items of a group, so neither are ids of another group.
    ///
    /// - Parameters:
    ///   - id: the id of the item on the shown group.
    public func widthUnits(of id: String) -> Int? {
        items.first(where: { $0.id == id }).map { Self.units(ofWidth: $0.width) }
    }

    /// The widest units the item `id` may take, or nil when the shown group holds no item with that id. The search
    /// walks the kind's `WidthUnits.unitRange(for:)` from its top and answers the first width the bar has room for,
    /// so a drag stops at the widest width that hides nothing. When no wider width fits, the answer is the
    /// units of the widest grid width that is no wider than the width the item has now: an on-grid width
    /// answers its own units, while a hand-set 75 points, which reads back as the 4 units of 82 points,
    /// answers the 3 units of 60 points. A drag that stops at the answer stops at a width a resize accepts,
    /// and an item narrower than the bottom of its kind's range has no such width and answers the floor.
    ///
    /// - Parameters:
    ///   - id: the id of the item on the shown group.
    public func maxUnits(for id: String) -> Int? {
        guard let item = items.first(where: { $0.id == id }) else { return nil }
        let allowed = WidthUnits.unitRange(for: item.kind)
        let floor = heldUnits(of: item)
        for units in stride(from: allowed.upperBound, through: allowed.lowerBound, by: -1) {
            if takesPlace(Self.resized(item, units: units), in: items) {
                return max(units, floor)
            }
        }
        return floor
    }

    /// Writes the width of the item `id` on the shown group, and nothing else. A number is always written as an
    /// explicit width, even when it is the width the item has now, and nil takes the explicit width back out, which
    /// makes the item Auto, with the default width of its kind. The numbers of a drag are clamped into the kind's
    /// `WidthUnits.unitRange(for:)` before they are turned into a width.
    ///
    /// - Parameters:
    ///   - id: the id of the item on the shown group.
    ///   - units: the units to resize to, or nil for Auto.
    /// - Returns: `.applied` with the width written, `.refused(.unknownItem)` when the shown group holds no item
    ///   with that id, and `.refused(.barFull)` when a larger width would hide an item the bar draws now. Every
    ///   refusal leaves the draft as it was.
    @discardableResult
    public mutating func resize(_ id: String, units: Int?) -> EditOutcome {
        guard !refusesEdits(to: layer) else { return .refused(.appTabLocked) }
        let current = items
        guard let index = current.firstIndex(where: { $0.id == id }) else { return .refused(.unknownItem) }
        let resized = Self.resized(current[index], units: units)
        guard takesPlace(resized, in: current) else { return .refused(.barFull) }
        var placed = current
        placed[index] = resized
        resultingConfig.setItems(placed, for: layer)
        return .applied
    }

    /// True when the item `updated`, a copy of an item of `items` with the width a resize gives it, may take its
    /// place in `items`. A width whose preferred and whose minimum are both not larger than the width the
    /// item has now can hide nothing, so it is allowed whatever the bar holds, while a width with either end
    /// larger is allowed only when `fits` finds no item the bar draws now hidden. Both ends are read because
    /// the layout drops items by their minimum widths: Auto on a slider held at a small hand-set minimum
    /// raises that minimum, and a raised minimum hides an item as much as a wider preferred width does. An
    /// id `items` does not hold cannot take a place at all.
    ///
    /// - Parameters:
    ///   - updated: the copy of the item a resize writes.
    ///   - items: the items of the shown group as they are now.
    private func takesPlace(_ updated: BarItem, in items: [BarItem]) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == updated.id }) else { return false }
        let old = items[index]
        let preferredGrows = updated.width.preferred > old.width.preferred
        let minimumGrows = updated.width.minimum > old.width.minimum
        guard preferredGrows || minimumGrows else { return true }
        var placed = items
        placed[index] = updated
        return fits(placed, placing: updated.id, before: items)
    }

    /// The copy of `item` a resize writes: every field of the item is kept, and only the width changes to the one
    /// `units` gives. `WidthUnits.width(for:units:current:)` clamps `units` into the kind's range and keeps a slider's
    /// minimum, so an ask past an end of the range writes the width of the last unit the kind allows, and neither
    /// `Int.min` nor `Int.max` traps on the way there. A nil `units` leaves the copy without an explicit width, which
    /// is Auto.
    ///
    /// - Parameters:
    ///   - item: the item of the shown group the resize edits.
    ///   - units: the units asked for, or nil for Auto.
    private static func resized(_ item: BarItem, units: Int?) -> BarItem {
        let width = units.map { WidthUnits.width(for: item.kind, units: $0, current: item.width) }
        return item.copy(explicitWidth: width)
    }

    /// The units a width holds on the grid: the units of the width the item asks for, which for an Auto item is the
    /// default width of its kind. A width no grid width answers still answers a number, never nil.
    ///
    /// - Parameters:
    ///   - width: the width the item lays out with, explicit or the kind's own.
    private static func units(ofWidth width: ItemWidth) -> Int {
        WidthUnits.units(forWidth: width.preferred)
    }

    /// The units `item` holds that a resize may write back without widening it, the floor of the units
    /// `maxUnits(for:)` answers. A resize clamps the units into the kind's range, so the units a drag reads
    /// back are not always a width the item can be resized to: `Self.units(ofWidth:)` rounds to the nearest
    /// unit, and a hand-set 75 point button reads back as the 4 units of 82 points, which is wider than the
    /// 75 it has and so needs room a full bar has none of. Those units answer one less, the 3 units of 60
    /// points, and an item wider than its own range keeps the units it has, since a resize to them clamps
    /// down into the range. The floor never falls below `WidthUnits.minimumUnits`. Only the preferred width
    /// is read: `WidthUnits.width(for:units:current:)` writes either a fixed width, whose minimum is its own
    /// preferred width, or a flexible one whose minimum is no larger than the minimum the item holds, so
    /// either end that grows is the preferred end.
    ///
    /// - Parameters:
    ///   - item: the item of the shown group the units are answered for.
    private func heldUnits(of item: BarItem) -> Int {
        let now = Self.units(ofWidth: item.width)
        let written = Self.resized(item, units: now)
        guard written.width.preferred > item.width.preferred else { return now }
        return max(now - 1, WidthUnits.minimumUnits)
    }
}
