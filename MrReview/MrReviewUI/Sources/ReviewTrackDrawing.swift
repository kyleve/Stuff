import MrReviewAPI
import SwiftUI

struct ReviewTrackDrawing<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    let files: [String: ProgressFile]
    let local: LocalProgress?
    let ticks: [Double]
    let preview: Double?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Canvas { context, size in
            for group in map.groups {
                segment(group, in: context, size: size)
            }
            let mid = size.height / 2
            if let preview, (0 ... 1).contains(preview) {
                let ghost = CGRect(x: size.width * preview - 1, y: mid - 8, width: 2, height: 16)
                context.fill(Path(ghost), with: .color(.secondary))
            }
            let x = min(
                size.width - 2,
                max(2, size.width * map.location(index, fraction: fraction)),
            )
            let pin = CGRect(x: x - 2, y: mid - 10, width: 4, height: 20)
            context.fill(
                Path(roundedRect: pin.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 4),
                with: .color(Color(.systemBackground)),
            )
            context.fill(Path(roundedRect: pin, cornerRadius: 2), with: .color(style.strip.pin))
        }
    }

    private func segment(_ group: Range<Int>, in context: GraphicsContext, size: CGSize) {
        let strip = style.strip
        let id = map.stops[group.lowerBound].group
        let file = files[id]
        let waiting = local?.waiting(id) == true
        let issue = local?.needsAttention(id) == true
        let active = group.contains(index)
        let height = active ? strip.selectedHeight : strip.height
        let start = size.width * map.starts[group.lowerBound]
        let end = size.width * map.starts[group.upperBound]
        let width = max(1, end - start - strip.gap)
        let rect = CGRect(
            x: (start + end - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height,
        )
        let path = Path(roundedRect: rect, cornerRadius: height / 2)
        var ink = context
        let state = waiting ? ProgressState.remaining : file?.state
        let reviewed = state == .reviewed || state == .acknowledged
        let fill = reviewed ? strip.reviewed : active ? strip.current : strip.remaining
        ink.clip(to: path)
        ink.fill(path, with: .color(fill))
        if reviewed, strip.distinguishReviewed {
            ink.fill(
                Path(CGRect(x: rect.minX, y: rect.midY - 1, width: width, height: 2)),
                with: .color(Color(.systemBackground)),
            )
        }
        if state == .skipped || waiting {
            var stripes = Path()
            for x in stride(from: rect.minX - height, through: rect.maxX, by: 6) {
                stripes.move(to: CGPoint(x: x, y: rect.maxY))
                stripes.addLine(to: CGPoint(x: x + (waiting ? 0 : height), y: rect.minY))
            }
            ink.stroke(stripes, with: .color(.secondary), lineWidth: 2)
        }
        if active {
            let positions = group.dropFirst().map { map.starts[$0] } + ticks.map { map.location(
                index,
                fraction: $0,
            ) }
            var last = rect.minX
            for position in positions {
                let x = size.width * position
                guard x - last >= 4, rect.maxX - x >= 4 else { continue }
                ink.fill(
                    Path(CGRect(x: x, y: rect.minY, width: 1, height: height)),
                    with: .color(Color(.systemBackground)),
                )
                last = x
            }
        }
        if issue || (file?.changed == true && state == .remaining && !waiting) {
            let dot = CGRect(x: rect.midX - 2, y: rect.minY - 7, width: 4, height: 4)
            context.fill(
                issue ? Path(dot) : Path(ellipseIn: dot),
                with: .color(issue ? .red : .orange),
            )
        }
    }
}
