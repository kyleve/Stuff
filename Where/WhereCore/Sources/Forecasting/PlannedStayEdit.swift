/// A change to one stay and the adjacent dates that move with it. The editor
/// previews these same values before the coordinator checks them at save time.
public struct PlannedStayEdit: Equatable, Sendable {
    let original: PlannedStay
    public let updated: PlannedStay
    public let previous: PlannedStay?
    public let next: PlannedStay?

    public init(
        replacing original: PlannedStay,
        with updated: PlannedStay,
        in stays: [PlannedStay],
    ) throws {
        guard original.id == updated.id
        else { throw PlannedStayRecord.ValidationError.mismatchedStayID }
        self.original = original
        self.updated = updated

        // Overlapping plans can share an endpoint. Only a unique, exact match
        // identifies a neighbor, and its other boundary must stay valid.
        func neighbor(
            at old: PlannedStay.DateWindow,
            movingTo new: PlannedStay.DateWindow,
            matching boundary: KeyPath<PlannedStay, PlannedStay.DateWindow>,
        ) -> PlannedStay? {
            guard old.isExact, new.isExact, old != new else { return nil }
            let matches = stays.filter {
                $0.id != original.id && $0[keyPath: boundary] == old
                    && $0.longestRange != original.longestRange
            }
            return matches.count == 1 ? matches.first : nil
        }

        if let earlier = neighbor(
               at: original.arrival,
               movingTo: updated.arrival,
               matching: \.departure,
           ),
           earlier.arrival.latest <= updated.arrival.earliest
        {
            previous = try PlannedStay(
                id: earlier.id,
                region: earlier.region,
                arrival: earlier.arrival,
                departure: updated.arrival,
            )
        } else {
            previous = nil
        }

        if let later = neighbor(
               at: original.departure,
               movingTo: updated.departure,
               matching: \.arrival,
           ),
           updated.departure.latest <= later.departure.earliest
        {
            next = try PlannedStay(
                id: later.id,
                region: later.region,
                arrival: updated.departure,
                departure: later.departure,
            )
        } else {
            next = nil
        }
    }

    var changes: [PlannedStay] {
        [updated, previous, next].compactMap(\.self)
    }

    public func applying(to planning: PlanningSnapshot) -> PlanningSnapshot {
        let changed = changes
        let unchanged = planning.stays.filter { stay in !changed.contains { $0.id == stay.id } }
        return PlanningSnapshot(stays: unchanged + changed, homeRegion: planning.homeRegion)
    }
}
