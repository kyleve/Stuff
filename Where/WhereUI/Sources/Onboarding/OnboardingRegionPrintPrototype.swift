#if DEBUG
    import RegionKit
    import SwiftUI

    /// A tiled security print using the display boundaries bundled with RegionKit.
    struct OnboardingRegionPrintPrototype: View {
        @Environment(\.locale) private var locale
        @Environment(\.stylesheet.onboarding.regionPrint) private var style
        @State private var artwork = RegionArtworkModel<[Region], [Outline]>()

        private static let states = RegionCatalog.shared.nodes.filter {
            $0.parentID == .unitedStates && $0.kind == .state
        }.compactMap(\.region)

        private static let provincesAndTerritories = RegionCatalog.shared.nodes.filter {
            $0.parentID == .canada && ($0.kind == .province || $0.kind == .territory)
        }.compactMap(\.region)

        static func regions(for locale: Locale) -> [Region] {
            locale.region == .canada ? provincesAndTerritories : states
        }

        var body: some View {
            let regions = Self.regions(for: locale)
            let outlines = artwork.artwork(for: regions) ?? []
            Canvas { context, size in
                draw(outlines, in: context, size: size)
            }
            .regionArtworkTask(id: regions, model: artwork) { cache in
                var outlines: [Outline] = []
                for region in regions {
                    guard !Task.isCancelled else { return nil }
                    let path = await cache.path(for: region, resolution: .small)
                    if let outline = Outline(path) {
                        outlines.append(outline)
                    }
                }
                return outlines
            }
        }

        private func draw(_ outlines: [Outline], in context: GraphicsContext, size: CGSize) {
            guard !outlines.isEmpty, size.width > 0, size.height > 0 else { return }
            // Fit a complete set on a small phone. Repeat it to fill a larger canvas.
            let columns = max(1, Int((size.width / style.pitch).rounded()))
            let minimumRows = (outlines.count + columns - 1) / columns
            let rows = max(minimumRows, Int((size.height / style.pitch).rounded()))
            let cell = CGSize(
                width: size.width / CGFloat(columns),
                height: size.height / CGFloat(rows),
            )
            let diameter = min(cell.width, cell.height) * style.outlineFraction
            let ink = GraphicsContext.Shading.color(.primary.opacity(style.opacity))

            for row in 0 ..< rows {
                // Alternating the placement and reading direction breaks up vertical columns.
                let reversed = !row.isMultiple(of: 2)
                let rowOffset: CGFloat = reversed ? style.staggerFraction : -style.staggerFraction
                for column in 0 ..< columns {
                    let position = reversed ? columns - 1 - column : column
                    let outline = outlines[(row * columns + position) % outlines.count]
                    let scale = diameter / max(outline.bounds.width, outline.bounds.height)
                    var stamp = context
                    stamp.translateBy(
                        x: cell.width * (CGFloat(column) + 0.5 + rowOffset),
                        y: cell.height * (CGFloat(row) + 0.5),
                    )
                    stamp.scaleBy(x: scale, y: scale)
                    stamp.translateBy(x: -outline.bounds.midX, y: -outline.bounds.midY)
                    stamp.stroke(
                        outline.path,
                        with: ink,
                        style: .regionOutline(lineWidth: style.lineWidth / scale),
                    )
                }
            }
        }

        private struct Outline {
            let path: Path
            let bounds: CGRect

            init?(_ path: Path) {
                let bounds = path.boundingRect
                guard bounds.width > 0, bounds.height > 0 else { return nil }
                self.path = path
                self.bounds = bounds
            }
        }
    }

    #Preview("Region outlines") {
        OnboardingRegionPrintPrototype()
            .whereBroadwayRoot()
    }
#endif
