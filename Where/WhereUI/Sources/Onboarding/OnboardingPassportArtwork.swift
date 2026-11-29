import RegionKit
import SwiftUI

struct OnboardingPassportArtwork: View {
    let regions: [Region]
    @Environment(\.stylesheet) private var stylesheet
    @State private var artwork = RegionArtworkModel<[Region], [Path]>()

    var body: some View {
        let style = stylesheet.onboarding
        ZStack {
            SecurityPrintRosette(
                tint: .primary,
                wobble: style.rosette.wobble,
                lineWidth: style.rosette.lineWidth,
                primaryRingSpacing: style.rosette.primaryRingSpacing,
                secondaryRingSpacing: style.rosette.secondaryRingSpacing,
                primaryOpacity: style.rosetteOpacity,
                secondaryOpacity: style.rosetteOpacity,
            )
            if let paths = artwork.artwork(for: regions) {
                HStack {
                    ForEach(paths.indices, id: \.self) { index in
                        RegionOutlineArtwork(
                            path: paths[index],
                            tint: .primary,
                            style: style.outline,
                        )
                    }
                }
            }
        }
        .regionArtworkTask(id: regions, model: artwork) { cache in
            var paths: [Path] = []
            for region in regions {
                await paths.append(cache.path(for: region, resolution: .medium))
            }
            return paths
        }
    }
}

#if DEBUG
    #Preview { OnboardingBackground().whereBroadwayRoot() }
#endif
