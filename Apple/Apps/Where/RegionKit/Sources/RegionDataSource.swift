import Foundation

/// Where the bundled region geometry came from, so the app can credit its data
/// the way it credits its code.
///
/// RegionKit owns this because RegionKit owns the polygons: provenance is a fact
/// about the data, not presentation. The values here are proper nouns, URLs, and
/// license terms, so they are deliberately **not** localized — the UI supplies
/// the translated framing around them, and reads ``fidelity`` rather than
/// inferring authority from a product name.
///
/// Coverage is derived from ``RegionCatalog`` rather than listed by hand, so a
/// regenerated catalog can't leave a region silently uncredited —
/// `RegionDataSourceTests` checks coverage for each region and purpose.
public struct RegionDataSource: Sendable, Hashable {
    enum Product: String, CaseIterable, Decodable, Hashable {
        case censusTIGER
        case censusCartographic
        case statcanDigital
        case statcanCartographic
        case overture

        var purposes: [RegionGeometryPurpose] {
            switch self {
                case .censusTIGER, .statcanDigital: [.tracking]
                case .censusCartographic, .statcanCartographic: [.display]
                case .overture: [.tracking, .display]
            }
        }

        var name: String {
            switch self {
                case .censusTIGER: "US Census Bureau TIGER/Line State and Equivalent Entities"
                case .censusCartographic: "US Census Bureau Cartographic Boundary Files (1:500,000)"
                case .statcanDigital: "Statistics Canada, Census Digital Boundary Files"
                case .statcanCartographic: "Statistics Canada, Census Cartographic Boundary Files"
                case .overture: "Overture Maps Foundation Divisions · 2026-11-18.0"
            }
        }

        func sourceURL(year: Int) -> URL? {
            switch self {
                case .censusTIGER:
                    return URL(string: "https://www2.census.gov/geo/tiger/TIGER\(year)/STATE/")
                case .censusCartographic:
                    return URL(
                        string: "https://www2.census.gov/geo/tiger/GENZ\(year)/shp/cb_\(year)_us_state_500k.zip",
                    )
                case .statcanDigital, .statcanCartographic:
                    let product = self == .statcanDigital ? "Digital" : "Cartographic"
                    return URL(
                        string: "https://geo.statcan.gc.ca/geo_wa/rest/services/\(year)/\(product)_boundary_files/MapServer",
                    )
                case .overture:
                    return URL(
                        string: "https://docs.overturemaps.org/blog/2026/11/18/release-notes/",
                    )
            }
        }

        var license: License {
            switch self {
                case .censusTIGER,
                     .censusCartographic: .publicDomain("US Government works — 17 U.S.C. § 105")
                case .statcanDigital, .statcanCartographic: .openGovernmentCanada
                case .overture: .openDatabase
            }
        }
    }

    /// The terms the geometry is available under.
    public enum License: Sendable, Hashable {
        /// A public-domain publication; the associated value names *why* it's in
        /// the public domain. Attribution is still requested for these.
        case publicDomain(String)
        case openDatabase
        case openGovernmentCanada
    }

    public enum Fidelity: Sendable, Hashable {
        case authoritative
        case community
    }

    private let product: Product

    /// The publisher’s boundary product name.
    public var name: String {
        product.name
    }

    public var purposes: [RegionGeometryPurpose] {
        product.purposes
            .filter { purpose in nodes.contains { $0.geometry?[purpose].product == product } }
    }

    /// Where the publisher documents the boundary set, when there is one.
    public let sourceURL: URL?
    /// The intermediate the bundled files were actually taken from, when the
    /// data didn't come straight from the publisher — a conversion we credit
    /// separately rather than implying we pulled from the primary source.
    public let obtainedFromURL: URL?
    public var license: License {
        product.license
    }

    public var fidelity: Fidelity {
        product == .overture ? .community : .authoritative
    }

    /// The regions this source provides geometry for, in catalog order.
    public let nodes: [RegionCatalog.Node]
    public var regions: [Region] {
        nodes.compactMap(\.region)
    }

    /// The published licence terms for the adapted geometry.
    public var licenseURL: URL? {
        switch license {
            case .openGovernmentCanada: URL(
                    string: "https://open.canada.ca/en/open-government-licence-canada",
                )
            case .publicDomain: nil
            case .openDatabase: URL(string: "https://opendatacommons.org/licenses/odbl/1-0/")
        }
    }

    /// Keep the exact adapted database available independently of the app and later releases.
    public var databaseURL: URL? {
        guard product == .overture else { return nil }
        return URL(
            string: "https://github.com/kyleve/Stuff/tree/8b0fab05429922f90cdef49b9d15da58e9c6b2b8/Apple/Apps/Where/RegionKit/Tools/source/europe",
        )
    }

    public static let europeanBoundaries = all.first { $0.product == .overture }

    /// Every data source behind the bundled geometry, each covering at least one
    /// catalog region.
    public static let all: [RegionDataSource] = sources(coveringRegionsIn: .shared)

    /// The sources for `catalog`'s regions. Split out from ``all`` so tests can
    /// drive it with a catalog of their own.
    static func sources(coveringRegionsIn catalog: RegionCatalog) -> [RegionDataSource] {
        Product.allCases.compactMap { product in
            let nodes = catalog.nodes.filter { node in
                product.purposes.contains { node.geometry?[$0].product == product }
            }
            guard let geometry = nodes.first?.geometry,
                  let purpose = product.purposes.first(where: { geometry[$0].product == product })
            else { return nil }
            return RegionDataSource(
                product: product,
                sourceURL: product.sourceURL(year: geometry[purpose].year),
                obtainedFromURL: nil,
                nodes: nodes,
            )
        }
    }
}
