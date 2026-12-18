import BroadwayUI
import SwiftUI

/// Render and hit-test exactly the same partition, including during a jump.
struct ReviewTrackPlot<Target: Hashable>: View {
    let track: ReviewTrack<Target>
    let window: ReviewTrackWindow<Target>
    let zoom: (Range<Int>) -> Void
    var subset: Range<Int>?

    @Environment(\.reviewStyle) private var style

    var body: some View {
        GeometryReader { area in
            ReviewTrackSurface(
                track: track,
                window: window,
                size: area.size,
                emphasis: window.selected.map { .init(group: $0) } ?? .zero,
                starts: window.projected ? .init(starts: window.display) : .zero,
                zoom: zoom,
            )
            .id(window.projected ? window.ranges.count : 0)
            .animation(style.strip.selectionAnimation, value: track.index)
        }
        .frame(height: style.strip.target)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reading position")
        .accessibilityValue(readingPosition)
        .accessibilityAdjustableAction { track.adjust($0 == .increment ? 1 : -1) }
        .accessibilityActions {
            if window.projected {
                ForEach(window.ranges, id: \.self) { range in
                    if range.count > 1 {
                        Button(rangeLabel(range)) { zoom(range) }
                    } else {
                        Button(rangeLabel(range)) {
                            track.jump(track.map.stops[range.lowerBound].id, nil)
                        }
                    }
                }
            }
        }
    }

    private var readingPosition: String {
        guard let subset else { return track.accessibilityValue }
        let summary = ReviewTrackSummary(
            map: track.map,
            range: subset,
            local: track.local,
            markers: track.markers,
        )
        return [
            "Reading \(track.accessibilityValue)",
            "Map showing \(track.map.rangeTitle(subset))",
            track.local == nil ? nil : summary.progress,
            summary.attention,
        ].compactMap(\.self).joined(separator: " · ")
    }

    private func rangeLabel(_ range: Range<Int>) -> String {
        let summary = ReviewTrackSummary(
            map: track.map,
            range: range,
            local: track.local,
            markers: track.markers,
        )
        let title = range.count == 1 ? track.label(range.lowerBound, 0) : "Zoom into \(track.map.rangeTitle(range))"
        let progress = range.count > 1 && track.local != nil ? summary.progress : nil
        return [title, progress, summary.attention]
            .compactMap(\.self).joined(separator: " · ")
    }
}

private struct ReviewTrackHint {
    let title: String
    let detail: String
    let attention: String?
}

private struct ReviewDestinationPreview: View {
    let hint: ReviewTrackHint
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.strip.labelGap) {
            Text(verbatim: hint.title).font(ReviewFont.callout.weight(.semibold))
                .lineLimit(4).truncationMode(.middle)
            Text(verbatim: hint.detail).font(ReviewFont.subheadline).foregroundStyle(.secondary)
            if let attention = hint.attention {
                Text(verbatim: attention).font(style.mark.label).foregroundStyle(style.mark.tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(style.strip.previewInset)
    }
}

private struct ReviewTrackSurface<Target: Hashable>: View, Animatable {
    let track: ReviewTrack<Target>
    let window: ReviewTrackWindow<Target>
    let size: CGSize
    nonisolated var emphasis: ReviewTrackVector
    nonisolated var starts: ReviewTrackVector
    let zoom: (Range<Int>) -> Void

    @Environment(\.reviewStyle) private var style
    @Environment(\.displayScale) private var displayScale
    @GestureState private var dragging = false
    @State private var target: BTooltipTarget<CGPoint>?
    @State private var choices: [Choice] = []
    @State private var choosing = false

    private struct Choice: Identifiable {
        let id: Target
        let fraction: Double
        let label: String
    }

    /// Two successive files can occupy the same slot while the surrounding
    /// groups gain or lose lines. Move their hit boundaries with the drawing.
    nonisolated var animatableData: AnimatablePair<ReviewTrackVector, ReviewTrackVector> {
        get { .init(emphasis, starts) }
        set { (emphasis, starts) = (newValue.first, newValue.second) }
    }

    private var visibleLayout: ReviewTrackLayout<Target> {
        layout(emphasis, projectedStarts: window.projected ? starts : nil)
    }

    private func layout(
        _ emphasis: ReviewTrackVector,
        projectedStarts: ReviewTrackVector? = nil,
    ) -> ReviewTrackLayout<Target> {
        ReviewTrackLayout(
            map: window.display,
            width: size.width,
            displayScale: displayScale,
            emphasis: emphasis,
            projectedStarts: projectedStarts,
            strip: style.strip,
        )
    }

    var body: some View {
        let scale = visibleLayout
        ReviewTrackDrawing(
            layout: scale,
            emphasis: emphasis,
            local: track.local,
            strip: style.strip,
            source: track.map,
            ranges: window.ranges,
            markers: track.markers,
            focus: style.mark.tint,
        )
        .equatable()
        .overlay {
            if let selected = window.selected {
                ReviewPin(
                    layout: scale,
                    emphasis: emphasis,
                    group: selected,
                    position: layout(.init(group: selected)).point(
                        in: selected,
                        fraction: track.fraction,
                    ),
                    ticks: track.ticks,
                    local: track.local,
                    preview: target?.point.map { Double($0.x) },
                )
            }
        }
        .contentShape(.rect)
        .onContinuousHover { phase in
            guard !dragging else { return }
            switch phase {
                case .ended: target = nil
                case let .active(point): inspect(point)
            }
        }
        .gesture(scrub)
        .onChange(of: dragging) {
            if !dragging {
                target = nil
            }
        }
        .onChange(of: window) { target = nil }
        .onChange(of: size) { target = nil }
        .tooltip(target: $target) { point in
            // Rules and confirmed decisions can arrive beneath a stationary
            // pointer. Keep the location, and read the current counts here.
            if let hint = hint(at: point) {
                ReviewDestinationPreview(hint: hint)
            }
        }
        .confirmationDialog("Choose a destination", isPresented: $choosing) {
            ForEach(choices) { choice in
                Button(choice.label) { track.jump(choice.id, choice.fraction) }
            }
        }
    }

    private func choice(_ slot: Int, at x: Double, in scale: ReviewTrackLayout<Target>) -> Choice {
        let index = window.projected ? window.ranges[slot].lowerBound : slot
        let fraction = scale.fraction(
            at: x,
            in: slot ..< slot + 1,
            changeTicks: track.map.unit == .file && index == track.index ? track.ticks : [],
        )
        return Choice(
            id: track.map.stops[index].id,
            fraction: fraction,
            label: track.label(index, fraction),
        )
    }

    private func inspect(_ point: CGPoint) {
        let rect = CGRect(origin: .zero, size: size)
        target = rect.contains(point) ? .init(
            selection: point,
            rect: rect,
            viewport: rect,
            point: point,
        ) : nil
    }

    private func hint(at point: CGPoint) -> ReviewTrackHint? {
        let scale = visibleLayout
        guard let slot = scale.index(at: point.x) else { return nil }
        let range = window.projected ? window.ranges[slot] : slot ..< slot + 1
        let map = track.map
        let summary = ReviewTrackSummary(
            map: map,
            range: range,
            local: track.local,
            markers: track.markers,
        )
        if range.count > 1 {
            let counts = track.local == nil ? "" : " · " + summary.progress
            return .init(
                title: map.rangeTitle(range) + counts,
                detail: map.stops[range.lowerBound].title + " … " + map.stops[range.upperBound - 1]
                    .title,
                attention: summary.attention,
            )
        } else {
            let destination = choice(slot, at: point.x, in: scale)
            let index = range.lowerBound
            let percent = map.localPosition(index, fraction: destination.fraction)
                .formatted(.percent.precision(.fractionLength(0)))
            return .init(
                title: destination.label,
                detail: map.distance(index, percent: percent),
                attention: summary.attention,
            )
        }
    }

    private var scrub: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragging) { _, state, _ in state = true }
            .onChanged { inspect($0.location) }
            .onEnded { value in
                target = nil
                let x = value.location.x
                guard CGRect(origin: .zero, size: size).contains(value.location) else { return }
                let scale = visibleLayout
                if window.projected, let slot = scale.index(at: x) {
                    let range = window.ranges[slot]
                    if range.count > 1 {
                        zoom(range)
                    } else {
                        let item = choice(slot, at: x, in: scale)
                        track.jump(item.id, item.fraction)
                    }
                    return
                }
                let hits = scale.candidates(at: x)
                if hits.count == 1, let i = hits.first {
                    let item = choice(i, at: x, in: scale)
                    track.jump(item.id, item.fraction)
                } else if hits.count > 1 {
                    choices = hits.map { choice($0, at: x, in: scale) }
                    choosing = true
                }
            }
    }
}
