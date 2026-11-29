import RegionKit
import SwiftUI

/// The region outlines shared by Locations, Elsewhere, and the onboarding preview.
struct RegionSilhouetteGrid: View {
    let regions: [Region]

    @Environment(\.stylesheet.locationsBackground) private var style
    @State private var artworkModel = RegionArtworkModel<[Region], LocationsBackgroundArtwork>()

    var body: some View {
        let requestedRegions = regions.filter { $0 != .other }
        GeometryReader { proxy in
            let items = artworkModel.artwork(for: requestedRegions)?
                .items(for: requestedRegions) ?? []
            let cells = LocationsBackgroundLayout.cells(
                count: items.count,
                in: proxy.size,
                preferredCellSize: style.preferredCellSize,
            )
            ZStack(alignment: .topLeading) {
                ForEach(cells) { cell in
                    let item = items[cell.artworkIndex]
                    RegionOutlineArtwork(
                        path: item.path,
                        tint: style.ink,
                        style: balancedArtwork(for: item.path),
                    )
                    .frame(width: cell.frame.width, height: cell.frame.height)
                    .position(x: cell.frame.midX, y: cell.frame.midY)
                }
            }
        }
        .clipped()
        .regionArtworkTask(id: requestedRegions, model: artworkModel) { cache in
            await LocationsBackgroundArtwork.load(regions: requestedRegions, cache: cache)
        }
    }

    private func balancedArtwork(for path: Path) -> WhereStylesheet.CardStyle.RegionShape.Artwork {
        var artwork = style.artwork
        let bounds = path.boundingRect
        let shortSide = min(bounds.width, bounds.height)
        guard shortSide > 0 else { return artwork }
        // Give slender regions more room without changing the shared geographic projection.
        artwork.scale *= min(
            style.maximumAspectScale,
            sqrt(max(bounds.width, bounds.height) / shortSide),
        )
        return artwork
    }
}

#if DEBUG
    #Preview("Region grid") {
        RegionSilhouetteGrid(regions: [.california, .newYork, .ontario])
            .whereBroadwayRoot()
    }
#endif
