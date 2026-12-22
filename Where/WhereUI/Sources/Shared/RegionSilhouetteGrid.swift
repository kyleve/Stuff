import RegionKit
import SwiftUI

/// Draws a repeating grid of region outlines over the caller's paper.
struct RegionSilhouetteGrid: View {
    let regions: [Region]
    var wall: WhereStylesheet.TileWall?

    @Environment(\.stylesheet.locationsBackground) private var style
    @State private var artworkModel = RegionArtworkModel<[Region], LocationsBackgroundArtwork>()

    var body: some View {
        let requestedRegions = regions.filter { $0 != .other }
        GeometryReader { proxy in
            let items = artworkModel.artwork(for: requestedRegions)?
                .items(for: requestedRegions) ?? []
            // Fit the same staggered lattice to two-to-one wall tiles.
            // Only the centers spread out. The outlines keep their aspect.
            let stretch: CGFloat = wall == nil ? 1 : 2
            let cells = LocationsBackgroundLayout.cells(
                count: requestedRegions.count,
                in: CGSize(width: proxy.size.width / stretch, height: proxy.size.height),
                preferredCellSize: wall?.height ?? style.preferredCellSize,
            )
            ZStack(alignment: .topLeading) {
                if let wall {
                    SubwayWall(style: wall, height: cells.first?.frame.height ?? wall.height)
                }
                ForEach(items.isEmpty ? [] : cells) { cell in
                    let item = items[cell.artworkIndex]
                    RegionOutlineArtwork(
                        path: item.path,
                        tint: style.ink,
                        style: balancedArtwork(for: item.path),
                    )
                    .frame(width: cell.frame.width, height: cell.frame.height)
                    .position(x: cell.frame.midX * stretch, y: cell.frame.midY)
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

private struct SubwayWall: View {
    let style: WhereStylesheet.TileWall
    let height: CGFloat

    var body: some View {
        Canvas(opaque: true) { context, size in
            let tile = style.tile.resolve(in: context.environment).cgColor
            let grout = style.grout.resolve(in: context.environment).cgColor
            context.withCGContext { graphics in
                SubwayMosaic(context: graphics).wall(
                    size: size,
                    height: height,
                    color: tile,
                    grout: grout,
                )
            }
        }
    }
}

#if DEBUG
    #Preview("Region grid") {
        RegionSilhouetteGrid(regions: [.california, .newYork, .ontario])
            .whereBroadwayRoot()
    }
#endif
