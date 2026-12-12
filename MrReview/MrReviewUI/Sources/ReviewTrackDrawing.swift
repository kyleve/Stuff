import MrReviewAPI
import SwiftUI

/// The pin moves on every scroll. The underlying map can be reused until
/// the selected group or one of the review decisions changes.
struct ReviewTrackDrawing<Target: Hashable>: View, Equatable {
    let map: ReviewMap<Target>
    let groupIndex: Int
    let local: LocalProgress?
    let strip: MrReviewStylesheet.Strip

    var body: some View {
        Canvas { context, size in
            for group in map.groups {
                segment(group, in: context, size: size)
            }
        }
    }

    private func segment(_ group: Range<Int>, in context: GraphicsContext, size: CGSize) {
        let id = map.stops[group.lowerBound].group
        let file = local?.file(id)
        let waiting = local?.waiting(id) == true
        let issue = local?.needsAttention(id) == true
        let active = group == map.groups[groupIndex]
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
        let state = waiting ? ProgressState.remaining : file?.state
        drawBand(state, in: context, rect: rect, strip: strip, active: active, waiting: waiting)
        if issue || (file?.changed == true && state == .remaining && !waiting) {
            let dot = CGRect(x: rect.midX - 2, y: rect.minY - 7, width: 4, height: 4)
            context.fill(
                issue ? Path(dot) : Path(ellipseIn: dot),
                with: .color(issue ? .red : .orange),
            )
        }
    }
}

private func drawBand(
    _ state: ProgressState?,
    in context: GraphicsContext,
    rect: CGRect,
    strip: MrReviewStylesheet.Strip,
    active: Bool = false,
    waiting: Bool = false,
) {
    let height = rect.height
    let path = Path(roundedRect: rect, cornerRadius: height / 2)
    var ink = context
    let reviewed = state == .reviewed || state == .acknowledged
    let fill = reviewed ? strip.reviewed : active ? strip.current : strip.remaining
    ink.clip(to: path)
    ink.fill(path, with: .color(fill))
    if reviewed, strip.distinguishReviewed {
        ink.fill(
            Path(CGRect(x: rect.minX, y: rect.midY - 1, width: rect.width, height: 2)),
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
}

struct ReviewLegend: View {
    let local: LocalProgress
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if local.hasDecisions {
                Text(verbatim: local.counts).fixedSize()
            } else {
                HStack {
                    swatch(.reviewed, "\(local.reviewedCount) reviewed")
                    if local.skippedCount > 0 {
                        swatch(.skipped, "\(local.skippedCount) skipped")
                    }
                    swatch(.remaining, "\(local.remaining.count) left")
                }
                .fixedSize()
            }
            Text(verbatim: "\(local.remaining.count) left").fixedSize()
            Color.clear.frame(width: 0, height: 0)
        }
        .foregroundStyle(.secondary)
    }

    private func swatch(_ state: ProgressState, _ label: String) -> some View {
        HStack(spacing: style.strip.labelGap) {
            Canvas { context, size in
                drawBand(
                    state,
                    in: context,
                    rect: CGRect(origin: .zero, size: size),
                    strip: style.strip,
                )
            }
            .frame(width: style.strip.inlineSpacing, height: style.strip.height)
            Text(verbatim: label)
        }
    }
}

struct ReviewPin: View {
    let location: Double
    let preview: Double?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let mid = size.height / 2
        if let preview, (0 ... 1).contains(preview) {
            let ghost = CGRect(x: size.width * preview - 1, y: mid - 8, width: 2, height: 16)
            context.fill(Path(ghost), with: .color(.secondary))
        }
        let x = min(size.width - 4, max(4, size.width * location))
        let stem = CGRect(x: x - 1.5, y: mid - 7, width: 3, height: 17)
        let head = CGRect(x: x - 4, y: mid - 11, width: 8, height: 8)
        func pin(inset: CGFloat, color: Color) {
            context.fill(
                Path(roundedRect: stem.insetBy(dx: inset, dy: inset), cornerRadius: 2),
                with: .color(color),
            )
            context.fill(
                Path(ellipseIn: head.insetBy(dx: inset, dy: inset)),
                with: .color(color),
            )
        }
        pin(inset: -1, color: Color(.systemBackground))
        pin(inset: 0, color: style.strip.pin)
    }
}
