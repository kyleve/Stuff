import Foundation

/// Projects region geometry and recorded coordinates into the same local space.
/// The longitude span is antimeridian-aware and longitude is corrected at the
/// region's mid-latitude so silhouettes and GPS constellations stay aligned.
public struct RegionArtworkProjection: Hashable, Sendable, Codable {
    let centerLongitude: Double
    let midLatitude: Double
    let longitudeCorrection: Double
    let width: Double
    let height: Double

    private enum CodingKeys: CodingKey {
        case centerLongitude
        case midLatitude
        case width
        case height
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let longitude = try values.decode(Double.self, forKey: .centerLongitude)
        let latitude = try values.decode(Double.self, forKey: .midLatitude)
        let width = try values.decode(Double.self, forKey: .width)
        let height = try values.decode(Double.self, forKey: .height)
        guard (-180 ... 180).contains(longitude), (-90 ... 90).contains(latitude),
              width > 0, width <= 360, height > 0, height <= 180
        else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath,
                debugDescription: "Invalid artwork extent",
            ))
        }
        self.init(centerLongitude: longitude, midLatitude: latitude, width: width, height: height)
    }

    public var minimum: CGPoint {
        CGPoint(x: -maximum.x, y: -maximum.y)
    }

    public var maximum: CGPoint {
        CGPoint(x: width * longitudeCorrection / 2, y: height / 2)
    }

    public init?(outlines: [RegionOutline]) {
        guard let box = BoundingBox.enclosing(outlines),
              let longitudeSpan = LongitudeSpan.enclosing(outlines, boundedBy: box)
        else { return nil }

        let latitude = (box.minLatitude + box.maxLatitude) / 2
        self.init(
            centerLongitude: longitudeSpan.center,
            midLatitude: latitude,
            width: longitudeSpan.degrees,
            height: box.maxLatitude - box.minLatitude,
        )
    }

    /// Store the geographic extent before simplification. Both the source and
    /// bundled paths use these exact values, including when a small island drops out.
    init(centerLongitude: Double, midLatitude: Double, width: Double, height: Double) {
        self.centerLongitude = centerLongitude
        self.midLatitude = midLatitude
        self.width = width
        self.height = height
        longitudeCorrection = max(cos(midLatitude * .pi / 180), 0.1)
    }

    public func point(for coordinate: Coordinate) -> CGPoint {
        let longitudeDelta = (coordinate.longitude - centerLongitude + 540)
            .truncatingRemainder(dividingBy: 360) - 180
        return CGPoint(
            x: longitudeDelta * longitudeCorrection,
            y: midLatitude - coordinate.latitude,
        )
    }

    /// Stop as soon as this part reaches the drawing tolerance. Tiny islands
    /// and lake holes can then be omitted before simplifying or building paths.
    func reachesExtent(_ extent: CGFloat, ring: [Coordinate]) -> Bool {
        guard extent > 0 else { return true }
        guard let first = ring.first else { return false }
        let origin = point(for: first)
        var minX = origin.x, maxX = origin.x, minY = origin.y, maxY = origin.y
        for vertex in ring.dropFirst() {
            let point = point(for: vertex)
            minX = min(minX, point.x)
            maxX = max(maxX, point.x)
            minY = min(minY, point.y)
            maxY = max(maxY, point.y)
            if maxX - minX >= extent || maxY - minY >= extent {
                return true
            }
        }
        return false
    }
}
