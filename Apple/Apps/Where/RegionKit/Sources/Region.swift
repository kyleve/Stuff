import Foundation

/// A geographic region we track presence in for purposes like state-residency
/// audits. Available regions include Canadian provinces and territories, US
/// jurisdictions and European countries.
///
/// A `Region` is a thin `Hashable` value wrapping a **stable string id**
/// (`rawValue`, e.g. `"us-CA"`, `"ca-ON"`) — the identifier used by SwiftData,
/// `Codable`, and lookup tables. It is **not** user-facing; use `localizedName`.
/// The set of available regions and each region's metadata (name, hierarchy,
/// boundary products) live in ``RegionCatalog``, loaded from the bundled
/// `regions.json` manifest, so adding a region is a data change, not a new case.
///
/// `.other` is the catch-all for any coordinate outside every loaded region (or
/// a manual day the user marks as "somewhere else"); it has no geometry and is
/// not a catalog entry.
public struct Region: Hashable, Sendable {
    /// The stable data identifier (e.g. `"us-CA"`, `"ca-ON"`). Never shown to
    /// the user — user-facing labels go through `localizedName`.
    public let rawValue: String

    /// Wraps `rawValue` **without** validating it against the catalog. Used to
    /// rehydrate stored/decoded ids (which must round-trip even if the catalog
    /// later changes) and to define the well-known conveniences.
    init(unchecked rawValue: String) {
        self.rawValue = rawValue
    }
}

/// Hand-written `Codable` rather than the compiler-synthesized one: a single
/// `rawValue` field would synthesize a *keyed* container (`{"rawValue":"us-CA"}`),
/// but we want the **bare id string** (`"us-CA"`). That keeps `Set<Region>` /
/// `[Region: Int]` and the persisted `regionRaws: [String]` round-tripping as
/// plain strings — matching what the former `String`-backed enum produced, so
/// stored SwiftData, widget snapshots, and backup archives stay compatible.
extension Region: Codable {
    /// Decodes the bare id string **without** catalog validation, so a stored
    /// region stays honest even if the catalog changes between writes and reads.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(unchecked: container.decode(String.self))
    }

    /// Encodes as the bare id string (see the type note above).
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
