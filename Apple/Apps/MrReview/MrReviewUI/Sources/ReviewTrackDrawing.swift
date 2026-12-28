import MrReviewAPI
import SwiftUI

/// The pin moves on every scroll. The underlying map can be reused until
/// the selected group or one of the review decisions changes.
struct ReviewTrackDrawing<Target: Hashable>: View, Equatable {
    let layout: ReviewTrackLayout<Target>
    let emphasis: ReviewTrackVector
    let local: LocalProgress?
    let strip: MrReviewStylesheet.Strip
    let source: ReviewMap<Target>
    let ranges: [Range<Int>]
    let markers: [String: ReviewTrackMarker]
    let focus: Color

    var body: some View {
        Canvas { context, size in
            for group in layout.map.groups.indices {
                segment(group, in: context, size: size)
            }
        }
    }

    private func segment(_ group: Int, in context: GraphicsContext, size: CGSize) {
        let range = ranges[group]
        // A plan page has one decision, irrespective of its section count.
        let decisions = source.unit == .page ? range.lowerBound ..< range.lowerBound + 1 : range
        let summary = ReviewTrackSummary(
            map: source,
            range: decisions,
            local: local,
            markers: markers,
        )
        let active = emphasis[group]
        let height = strip.height + active * (strip.selectedHeight - strip.height)
        let band = layout.visibleSegment(group)
        let width = band.upperBound - band.lowerBound
        let rect = CGRect(
            x: band.lowerBound,
            y: (size.height - height) / 2,
            width: width,
            height: height,
        )
        let state: ProgressState = summary.reviewed == decisions.count ? .reviewed : .remaining
        drawBand(state, in: context, rect: rect, strip: strip, active: active)
        if state == .remaining, summary.reviewed + summary.skipped + summary.waiting > 0 {
            var ink = context
            ink.clip(to: Path(roundedRect: rect, cornerRadius: height / 2))
            var start = 0
            func drawPart(_ count: Int, state: ProgressState, waiting: Bool = false) {
                guard count > 0 else { return }
                let left = layout.snapped(width * Double(start) / Double(decisions.count))
                start += count
                let right = layout.snapped(width * Double(start) / Double(decisions.count))
                let part = CGRect(
                    x: rect.minX + left,
                    y: rect.minY,
                    width: right - left,
                    height: height,
                )
                drawBand(state, in: ink, rect: part, strip: strip, active: active, waiting: waiting)
            }
            drawPart(summary.reviewed, state: .reviewed)
            drawPart(summary.skipped, state: .skipped)
            drawPart(summary.waiting, state: .remaining, waiting: true)
        }
        if range.lowerBound < source.fileOffset {
            let inner = rect.insetBy(dx: 2, dy: 2)
            if inner.width > 0, inner.height > 0 {
                context.fill(
                    Path(roundedRect: inner, cornerRadius: height / 2),
                    with: .color(Color(.systemBackground)),
                )
            }
        }
        drawMarkers(summary, rect: rect, context: context)
    }

    private func drawMarkers(
        _ summary: ReviewTrackSummary,
        rect: CGRect,
        context: GraphicsContext,
    ) {
        let count = [summary.issue || summary.changed, summary.critical > 0, summary.focusCount > 0]
            .count(where: { $0 })
        var index = 0
        func next() -> CGRect {
            defer { index += 1 }
            return strip.markerFrame(index, count: count, above: rect)
        }
        if summary.issue || summary.changed {
            let rect = next()
            context.fill(
                summary.issue ? Path(rect) : Path(ellipseIn: rect),
                with: .color(summary.issue ? .red : .orange),
            )
        }
        if summary.critical > 0 {
            let rect = next()
            var diamond = Path()
            diamond.move(to: CGPoint(x: rect.minX, y: rect.midY))
            diamond.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            diamond.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            diamond.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            diamond.closeSubpath()
            context.fill(diamond, with: .color(.orange))
        }
        if summary.focusCount > 0 {
            let dot = next()
            if strip.distinguishReviewed {
                context.stroke(
                    Path(ellipseIn: dot.insetBy(dx: 0.5, dy: 0.5)),
                    with: .color(focus),
                    lineWidth: 1,
                )
            } else {
                context.fill(Path(ellipseIn: dot), with: .color(focus))
            }
        }
    }
}

extension MrReviewStylesheet.Strip {
    /// Keep each file's marks over its own band. Stacking uses the spare
    /// height in the scrubber without widening small files or dropping marks.
    func markerFrame(_ index: Int, count: Int, above band: CGRect) -> CGRect {
        let size = min(markerDiameter, band.width)
        let step = size + labelGap / 2
        let span = size + CGFloat(count - 1) * step
        let stacked = span > band.width
        let x = stacked ? band.midX - size / 2 : band.midX - span / 2 + CGFloat(index) * step
        let y = stacked
            ? band.minY - CGFloat(count - index) * (size + gap)
            : band.minY - labelGap * 1.5 - size
        return CGRect(x: x, y: y, width: size, height: size)
    }
}

private func drawBand(
    _ state: ProgressState?,
    in context: GraphicsContext,
    rect: CGRect,
    strip: MrReviewStylesheet.Strip,
    active: Double = 0,
    waiting: Bool = false,
) {
    let height = rect.height
    let path = Path(roundedRect: rect, cornerRadius: height / 2)
    var ink = context
    let reviewed = state == .reviewed || state == .acknowledged
    let fill = reviewed ? strip.reviewed : active > 0 ? strip.remaining.mix(
        with: strip.current,
        by: active,
    ) : strip.remaining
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
        // A narrow file can otherwise clip both waiting stripes at its edges.
        let spacing: CGFloat = 6
        let start = waiting && rect.width <= spacing ? rect.midX : rect.minX - height
        for x in stride(from: start, through: rect.maxX, by: spacing) {
            stripes.move(to: CGPoint(x: x, y: rect.maxY))
            stripes.addLine(to: CGPoint(x: x + (waiting ? 0 : height), y: rect.minY))
        }
        ink.stroke(stripes, with: .color(.secondary), lineWidth: 2)
    }
}

struct ReviewLegend: View {
    let local: LocalProgress
    var subset: ReviewTrackSummary?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if let subset, subset.waiting > 0 {
                Text(verbatim: subset.progress).fixedSize()
            } else if subset == nil, local.hasDecisions {
                Text(verbatim: local.counts).fixedSize()
            } else {
                HStack {
                    swatch(.reviewed, "\(subset?.reviewed ?? local.reviewedCount) reviewed")
                    if (subset?.skipped ?? local.skippedCount) > 0 {
                        swatch(.skipped, "\(subset?.skipped ?? local.skippedCount) skipped")
                    }
                    swatch(.remaining, "\(subset?.remaining ?? local.remaining.count) left")
                }
                .fixedSize()
            }
            Text(verbatim: "\(subset?.remaining ?? local.remaining.count) left").fixedSize()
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

/// Move a single pin between the two bands. Fading a fixed copy of the
/// previous band leaves its fill over the neighbors as that file shrinks.
struct ReviewPin<Target: Hashable>: View, Animatable {
    let layout: ReviewTrackLayout<Target>
    let emphasis: ReviewTrackVector
    let group: Int
    nonisolated var position: Double
    let ticks: [Double]
    let local: LocalProgress?
    let preview: Double?
    @Environment(\.reviewStyle) private var style

    nonisolated var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let mid = size.height / 2
        for (i, weight) in emphasis.weights
            where layout.map.groups.indices.contains(i) && weight > 0
        {
            let band = layout.visibleSegment(i)
            let width = band.upperBound - band.lowerBound
            let height = style.strip.selectedHeight
            let rect = CGRect(x: band.lowerBound, y: mid - height / 2, width: width, height: height)
            var ink = context
            ink.opacity *= weight
            drawProgress(i, in: &ink, rect: rect)
        }
        if let preview, (0 ... size.width).contains(preview) {
            let ghost = CGRect(x: layout.snapped(preview) - 1, y: mid - 8, width: 2, height: 16)
            context.fill(Path(ghost), with: .color(.secondary))
        }
        drawPin(in: &context, x: layout.snapped(min(size.width - 4, max(4, position))), mid: mid)
    }

    private func drawProgress(_ index: Int, in ink: inout GraphicsContext, rect: CGRect) {
        let id = layout.map.stops[layout.map.groups[index].lowerBound].group
        let hasDecision = local?
            .waiting(id) == true || (local?.file(id)?.state ?? .remaining) != .remaining
        let height = rect.height
        let width = rect.width
        ink.clip(to: Path(roundedRect: rect, cornerRadius: height / 2))
        // On a decided file, leave the stripes and completion line visible
        // below the fill even when the reader reaches the end.
        let bar = CGRect(
            x: rect.minX,
            y: rect.minY,
            width: min(width, max(0, layout.snapped(position) - rect.minX)),
            height: hasDecision ? style.strip.decisionFillHeight : height,
        )
        ink.fill(Path(bar), with: .color(style.strip.pin))
        guard index == group else { return }
        for tick in layout.visibleTicks(ticks, in: index) {
            ink.fill(
                Path(CGRect(x: tick.x, y: rect.minY, width: 1, height: height)),
                with: .color(Color(.systemBackground)),
            )
        }
    }

    private func drawPin(in context: inout GraphicsContext, x: CGFloat, mid: CGFloat) {
        let stem = CGRect(x: x - 1, y: mid - 6, width: 2, height: 12)
        let head = CGRect(x: x - 3, y: mid - 8, width: 6, height: 6)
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
