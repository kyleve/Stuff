import Foundation

/// One drawable region boundary: a single exterior ring tagged with a
/// display title and, when known, the `Region` it belongs to. A
/// MultiPolygon feature expands into several `RegionOutline`s (one per
/// sub-polygon). Interior rings accompany their exterior so a map can cut out holes when filling a
/// polygon.
public struct RegionOutline: Identifiable, Sendable, Hashable {
    /// Typed identity (never a raw `String`): the title plus a running
    /// index, unique within a set of outlines so SwiftUI
    /// `ForEach` stays stable even when one feature yields many rings or
    /// several features share a title.
    public struct ID: Hashable, Sendable {
        public let title: String
        public let index: Int
    }

    public let id: ID
    /// Human-readable label: a `Region.localizedName` (e.g. "California").
    public let title: String
    /// The catalog region that owns this outline, when known.
    public let region: Region?
    /// The exterior ring, in order.
    public let coordinates: [Coordinate]
    public let holes: [[Coordinate]]

    init(
        id: ID,
        title: String,
        region: Region?,
        coordinates: [Coordinate],
        holes: [[Coordinate]] = [],
    ) {
        self.id = id
        self.title = title
        self.region = region
        self.coordinates = coordinates
        self.holes = holes
    }

    /// Hash on identity alone. Each result assigns unique IDs, so this
    /// avoids walking the (often thousands-of-points)
    /// coordinate ring on every `Set`/dictionary insertion. The
    /// synthesized `==` still compares every field, so value equality is
    /// unchanged and the `a == b ⇒ hash(a) == hash(b)` contract holds.
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension BoundingBox {
    /// The smallest box enclosing every coordinate of every outline, or
    /// `nil` when `outlines` is empty. Reuses the shared
    /// `enclosing(_:)` coordinate core so the region-map viewer frames
    /// its camera from the same math the attributor pre-pass uses.
    public static func enclosing(_ outlines: [RegionOutline]) -> BoundingBox? {
        enclosing(outlines.lazy.flatMap(\.coordinates))
    }
}
