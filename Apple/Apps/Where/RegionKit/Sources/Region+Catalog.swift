import Foundation

extension Region: RawRepresentable {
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

extension Region {
    /// User-facing name for this region, resolved through ``RegionCatalog`` (a
    /// `localizationKey` from the bundled string catalog when present, otherwise
    /// the manifest's English `name`).
    public var localizedName: String {
        RegionCatalog.shared.localizedName(for: self)
    }

    /// Search by displayed name, catalog name, country code or alias.
    public func matchesName(_ query: String) -> Bool {
        guard let node = RegionCatalog.shared.node(for: self) else {
            return localizedName.localizedStandardContains(query)
        }
        return node.matchesName(query)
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
