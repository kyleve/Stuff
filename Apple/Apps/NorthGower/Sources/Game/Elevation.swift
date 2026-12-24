import simd

struct Bridge: Decodable {
    let x, z, heading, length, left, right, start, end, approach, exit: Float
    let leftInset, rightInset: Float?

    struct Crossing {
        let center: SIMD2<Float>
        let barrier: Bool
        let deck: Float?
    }

    /// The rails flare out over the approaches. At an oblique crossing
    /// the two rails can start at different distances from the midpoint.
    func crossing(at point: SIMD2<Float>) -> Crossing? {
        let center = SIMD2(x, z)
        let offset = point - center
        let along = simd_dot(offset, heading.offset(right: 0, forward: 1))
        let past = abs(along) - length / 2
        guard past <= (along < 0 ? approach : exit) + 0.7 else { return nil }
        let across = simd_dot(offset, heading.offset(right: 1, forward: 0))
        let first = -length / 2 + (across < 0 ? leftInset ?? 0 : 0)
        let last = length / 2 - (across >= 0 ? rightInset ?? 0 : 0)
        let flare = max(0, first - along, along - last) * 0.09
        let rail = (across < 0 ? left : right) - 0.19 + flare
        let barrier = along >= first - approach - 0.7 && along <= last + exit + 0.7 &&
            abs(abs(across) - rail) < 0.97
        let onDeck = past <= 0 && across >= -left && across <= right
        guard barrier || onDeck else { return nil }
        let t = 0.5 + along / length
        let crown = start + t * (end - start) + 0.09 * sin(t * .pi) - 0.013 * abs(across)
        return Crossing(center: center, barrier: barrier, deck: onDeck ? crown : nil)
    }
}

struct Elevation {
    let span: Int
    let heights: [Int16]
    private let bridges: [Bridge]

    init(span: Int, heights: [Int16], bridges: [Bridge]) {
        self.span = span
        self.heights = heights
        self.bridges = bridges
    }

    func crossing(at point: SIMD2<Float>) -> Bridge.Crossing? {
        for bridge in bridges {
            if let crossing = bridge.crossing(at: point) {
                return crossing
            }
        }
        return nil
    }

    func surface(_ point: SIMD2<Float>) -> Float {
        crossing(at: point)?.deck ?? earth(point)
    }

    func earth(_ point: SIMD2<Float>) -> Float {
        let width = span + 1
        let u = (point.x + Float(span / 2)).clamped(0, Float(span))
        let v = (point.y + Float(span / 2)).clamped(0, Float(span))
        let x = min(span - 1, Int(u))
        let z = min(span - 1, Int(v))
        let i = z * width + x
        let a = u - Float(x)
        let b = v - Float(z)
        // The SW–NE diagonal matches the two ground triangles rendered by
        // Metal. Bilinear interpolation puts tyres in the air over ditches.
        let cm = if a + b <= 1 {
            Float(heights[i]) * (1 - a - b) + Float(heights[i + 1]) * a + Float(
                heights[i + width],
            ) *
                b
        } else {
            Float(heights[i + width + 1]) * (a + b - 1) +
                Float(heights[i + 1]) * (1 - b) + Float(heights[i + width]) * (1 - a)
        }
        return 90 + cm * 0.01
    }
}

/// Sidewalks and islands are laid over the surface, including the bridge
/// crown. Interpolate heights at the corners, where the curb can drop.
struct Slab {
    let corners: [SIMD3<Float>]

    init(_ slab: Survey.Walkway, ground: Elevation) {
        corners = slab.corners.map { SIMD3($0.x, $0.y, ground.surface(SIMD2($0.x, $0.y)) + $0.z) }
    }

    func top(at point: SIMD2<Float>) -> Float? {
        func triangle(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) -> Float? {
            let edge = b - a
            let far = c - a
            let dx = point.x - a.x
            let dz = point.y - a.y
            let area = edge.x * far.y - edge.y * far.x
            guard area != 0 else { return nil }
            let u = (dx * far.y - dz * far.x) / area
            let v = (dz * edge.x - dx * edge.y) / area
            guard u >= -0.00001, v >= -0.00001, u + v <= 1.00001 else { return nil }
            return a.z + u * edge.z + v * far.z
        }

        return triangle(corners[0], corners[1], corners[2]) ?? triangle(
            corners[0],
            corners[2],
            corners[3],
        )
    }
}
