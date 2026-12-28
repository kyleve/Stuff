import Foundation

/// Ordered display rings and the original frame for visit dots.
/// Render each ring as a closed path. Full detail retains the original closing vertex.
public struct RegionArtwork: Equatable, Sendable {
    public let projection: RegionArtworkProjection
    public let rings: [[Coordinate]]

    public enum Resolution: String, Sendable {
        case full
        case medium
        case small
        case micro
    }

    /// Only these files can be requested from the artwork index.
    enum Drawing: String, Sendable {
        case medium
        case small
        case micro
        case mainIslands = "small-main-islands"
        case wide = "medium-wide"
    }

    public struct Key: Hashable, Sendable {
        enum Source: Hashable, Sendable {
            case original
            case drawing(Drawing)
        }

        let region: Region
        let source: Source

        public init(region: Region, resolution: Resolution) {
            self.region = region
            source = switch resolution {
                case .full: .original
                case .medium: .drawing(.medium)
                case .small: .drawing(.small)
                case .micro: .drawing(.micro)
            }
        }

        private init(region: Region, drawing: Drawing) {
            self.region = region
            source = .drawing(drawing)
        }

        public static func picker(_ region: Region) -> Self {
            Self(region: region, drawing: region.rawValue == "us-HI" ? .mainIslands : .small)
        }

        public static func watermark(
            _ region: Region,
            including points: some Sequence<Coordinate>,
        ) -> Self {
            if prefersMainland(region), !points.allSatisfy(isNearIberia) {
                return Self(region: region, drawing: .wide)
            }
            return Self(region: region, drawing: .medium)
        }
    }

    static func prefersMainland(_ region: Region) -> Bool {
        region.rawValue == "pt" || region.rawValue == "es"
    }

    /// The cutoff runs through open water west of Iberia. Visits on the
    /// Atlantic islands need a wider frame than the ordinary stamp.
    static func isNearIberia(_ coordinate: Coordinate) -> Bool {
        coordinate.longitude >= -11
    }
}
