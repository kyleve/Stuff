import RegionKit
import SwiftUI

extension RegionArtwork {
    var path: Path {
        var path = Path()
        // Invisible moves keep the original frame when simplification drops
        // an outlying vertex or island.
        path.move(to: projection.minimum)
        path.move(to: projection.maximum)
        for ring in rings {
            guard let first = ring.first else { continue }
            path.move(to: projection.point(for: first))
            for coordinate in ring.dropFirst() {
                path.addLine(to: projection.point(for: coordinate))
            }
            path.closeSubpath()
        }
        return path
    }
}
