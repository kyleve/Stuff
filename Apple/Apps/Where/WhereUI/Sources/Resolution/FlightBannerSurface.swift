import RegionKit
import SwiftUI

struct FlightBannerSurface: View {
    let regions: [Region]
    @Environment(\.stylesheet.flightStatus) private var style
    @Environment(\.stylesheet.locationsBackground.showsInk) private var showsInk

    var body: some View {
        let shape = style.shape
        ZStack {
            if style.surface.usesReflection {
                if style.usesOpaquePaper {
                    shape.fill(style.paper)
                } else {
                    shape.fill(.clear).glassEffect(.regular, in: shape)
                }
            }
            if showsInk, !regions.isEmpty {
                RegionSilhouetteGrid(regions: regions)
                    .clipShape(shape)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .matteSurface(style.surface, tint: style.ink, in: shape)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview {
        FlightStatusBanner.snapshotPreviews
    }
#endif
