import simd

/// An undirected section of street track, or one of the curves through
/// a junction. Exits are ordered from left to right as seen on approach.
struct RailLine: Decodable {
    struct Station: Decodable {
        let x, z, heading: Float
        let metres: Double

        var position: SIMD2<Float> {
            [x, z]
        }
    }

    struct Exit: Decodable {
        let line: Int
        let reverse: Bool
        let turn: Float
        let street: String
    }

    let street: String?
    let start, end: [Exit]
    let points: [Station]

    var length: Double {
        points.last?.metres ?? 0
    }

    func pose(at metres: Double) -> Pose {
        var low = 0
        var high = points.count - 1
        while high - low > 1 {
            let mid = (low + high) / 2
            if points[mid].metres < metres {
                low = mid
            } else {
                high = mid
            }
        }
        let a = points[low]
        let b = points[high]
        let t = Float((metres - a.metres) / (b.metres - a.metres))
        let position = a.position + t * (b.position - a.position)
        let heading = a.heading + t * (b.heading - a.heading).wrappedAngle
        return Pose(x: position.x, z: position.y, heading: heading)
    }
}

extension Float {
    var wrappedAngle: Float {
        atan2(sin(self), cos(self))
    }
}
