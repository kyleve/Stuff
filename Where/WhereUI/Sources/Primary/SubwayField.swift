import SwiftUI

/// The views that choose the name, count and map positions each contribute
/// their own bounds. Resolving them together keeps all cuts on the same grid.
struct SubwayCardArtwork: PreferenceKey {
    struct Count {
        let days: Int
        let digits: SubwayInscription
        let bounds: Anchor<CGRect>
    }

    struct Map {
        let path: Path
        let bounds: Anchor<CGRect>
    }

    var name: SubwayInscription?
    var count: Count?
    var map: Map?
    var track: Anchor<CGRect>?

    static var defaultValue: Self {
        Self()
    }

    static func reduce(value: inout Self, nextValue: () -> Self) {
        let next = nextValue()
        value.name = value.name ?? next.name
        value.count = value.count ?? next.count
        value.map = value.map ?? next.map
        value.track = value.track ?? next.track
    }
}

struct SubwayField: View {
    let style: WhereStylesheet.Mosaic
    let field: Color
    let ink: Color
    let artwork: SubwayCardArtwork
    let progress: RegionCardProgress

    var body: some View {
        GeometryReader { proxy in
            let grid = SubwayGrid(
                size: proxy.size,
                letterPitch: style.letterPitch,
                inscription: artwork.name,
            )
            SubwayTablet(
                grid: grid,
                style: style,
                field: field,
                ink: ink,
                map: artwork.map.map { ($0.path, proxy[$0.bounds]) },
            )
            if let count = artwork.count {
                SubwayNumerals(
                    grid: grid,
                    digits: count.digits,
                    frame: proxy[count.bounds],
                    ink: ink,
                )
                .id(count.days)
                .transition(.opacity)
            }
            if let track = artwork.track {
                SubwayProgress(progress: progress, grid: grid, bounds: proxy[track])
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Keep the static field separate from the changing count and progress.
private struct SubwayTablet: View {
    let grid: SubwayGrid
    let style: WhereStylesheet.Mosaic
    let field: Color
    let ink: Color
    let map: (path: Path, bounds: CGRect)?

    var body: some View {
        Canvas(opaque: true) { context, size in
            let base = field.resolve(in: context.environment).cgColor
            let ivory = ink.resolve(in: context.environment).cgColor
            context.withCGContext { graphics in
                let mosaic = SubwayMosaic(context: graphics)
                mosaic.tablet(size: size, grid: grid, field: base, letters: ivory)
                if let map {
                    mosaic.silhouette(
                        path: map.path.cgPath,
                        in: map.bounds,
                        pitch: grid.pitch,
                        origin: grid.origin,
                        ink: ivory,
                        style: style.silhouette,
                    )
                }
            }
        }
    }
}

/// Fade only the changing numerals under the card's day-count animation.
private struct SubwayNumerals: View {
    let grid: SubwayGrid
    let digits: SubwayInscription
    let frame: CGRect
    let ink: Color

    var body: some View {
        Canvas { context, _ in
            let ivory = ink.resolve(in: context.environment).cgColor
            context.withCGContext { graphics in
                SubwayMosaic(context: graphics).numerals(
                    digits,
                    in: frame,
                    grid: grid,
                    ink: ivory,
                )
            }
        }
    }
}

#if DEBUG
    #Preview { RegionSummaryCard.snapshotPreviews }
#endif
