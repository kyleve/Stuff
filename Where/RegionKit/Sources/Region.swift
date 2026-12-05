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
public struct Region: Hashable, Sendable, RawRepresentable {
    /// The stable data identifier (e.g. `"us-CA"`, `"ca-ON"`). Never shown to
    /// the user — user-facing labels go through `localizedName`.
    public let rawValue: String

    /// Wraps `rawValue` **without** validating it against the catalog. Used to
    /// rehydrate stored/decoded ids (which must round-trip even if the catalog
    /// later changes) and to define the well-known conveniences.
    init(unchecked rawValue: String) {
        self.rawValue = rawValue
    }

    /// Creates a region only if `rawValue` names a catalog region (or is the
    /// `.other` sentinel), returning `nil` otherwise — matching the former
    /// enum's failable initializer. Use it for untrusted input (an intent
    /// parameter, a Spotlight id); rehydrate values the app itself produced
    /// through the `Codable` path or ``init(unchecked:)`` so a valid stored id
    /// is never dropped.
    public init?(rawValue: String) {
        if rawValue == Region.other.rawValue {
            self = .other
        } else if RegionCatalog.shared.contains(id: rawValue) {
            self.init(unchecked: rawValue)
        } else {
            return nil
        }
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

extension Region {
    /// User-facing name for this region, resolved through ``RegionCatalog`` (a
    /// `localizationKey` from the bundled string catalog when present, otherwise
    /// the manifest's English `name`).
    public var localizedName: String {
        RegionCatalog.shared.localizedName(for: self)
    }

    /// Match the displayed name and common ways to ask for the United Kingdom.
    public func matchesName(_ query: String) -> Bool {
        if localizedName.localizedStandardContains(query) {
            return true
        }
        guard RegionCatalog.shared.node(for: self)?.kind == .country else { return false }
        if rawValue == query.lowercased() {
            return true
        }
        guard rawValue == "gb" else { return false }
        return ["UK", "U.K.", "Great Britain", "United Kingdom"].contains {
            $0.localizedStandardContains(query)
        }
    }

    /// Stable `region://regions/<id>` identity, built with ``RegionURL``, for
    /// logging/tooling correlation (e.g. a Periscope `LogEvent.externalID`) so
    /// every event about one region shares a namespaced key. Distinct from the
    /// bare-`rawValue` `Codable` used for storage — this is the tooling
    /// identity, not the persisted form.
    public var regionURL: URL {
        RegionURL.url(collection: "regions", type: rawValue, items: [:])
    }
}

// MARK: - Well-known regions

extension Region {
    /// The catch-all sentinel: any coordinate outside every loaded region. Has
    /// no geometry and is not a catalog entry.
    public static let other = Region(unchecked: "other")

    /// Removed from the catalog. Readers can discard a stale picker row, but
    /// must never reinterpret this identifier as a country or as Other.
    public static let retiredUnionID = "european-union"

    /// Frequently used regions in app defaults and previews.
    public static let california = Region(unchecked: "us-CA")
    public static let newYork = Region(unchecked: "us-NY")
    public static let ontario = Region(unchecked: "ca-ON")
    public static let france = Region(unchecked: "fr")
}

// MARK: - CaseIterable compatibility

extension Region: CaseIterable {
    /// Every available region in canonical (catalog) order, followed by the
    /// `.other` sentinel. Callers that want only the *available* regions (no
    /// `.other`) use ``RegionCatalog/all`` directly.
    public static var allCases: [Region] {
        RegionCatalog.shared.all + [.other]
    }
}
