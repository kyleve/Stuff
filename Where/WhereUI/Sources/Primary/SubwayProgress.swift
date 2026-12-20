import SwiftUI

/// Keep the fill continuous under the tile mask. A one-day visit can color
/// part of a tile and the bar can sweep smoothly as the count changes.
struct SubwayProgress: View {
    let progress: RegionCardProgress
    let grid: SubwayGrid
    let bounds: CGRect

    var body: some View {
        let track = grid.aligned(bounds)
        let ink = progress.contentTint
        ZStack(alignment: .leading) {
            ink.opacity(0.18)
            if let upper = progress.estimatedFraction {
                ink.opacity(progress.estimatedProgressOpacity)
                    .frame(width: track.width * upper)
                if let lower = progress.lowerFraction {
                    ink.opacity(progress.estimatedProgressOpacity)
                        .frame(width: track.width * lower)
                    ink.frame(width: grid.pitch)
                        .offset(x: track.width * lower)
                }
            }
            ink.frame(width: track.width * progress.recordedFraction)
        }
        .frame(width: track.width, height: track.height)
        .mask(SubwayProgressTiles(pitch: grid.pitch))
        .position(x: track.midX, y: track.midY)
    }
}

private struct SubwayProgressTiles: View {
    let pitch: CGFloat

    var body: some View {
        Canvas { context, size in
            let joint = pitch * 0.085
            for row in 0 ..< Int((size.height / pitch).rounded()) {
                for column in 0 ..< Int((size.width / pitch).rounded()) {
                    let cell = CGRect(
                        x: CGFloat(column) * pitch,
                        y: CGFloat(row) * pitch,
                        width: pitch,
                        height: pitch,
                    )
                    let tile = cell.insetBy(dx: joint, dy: joint)
                    context.fill(Path(tile), with: .color(.white))
                }
            }
        }
    }
}

#if DEBUG
    #Preview { RegionSummaryCard.snapshotPreviews }
#endif
