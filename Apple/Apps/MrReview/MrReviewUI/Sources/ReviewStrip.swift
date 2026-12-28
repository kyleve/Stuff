import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ReviewStrip<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    var displayPath: (Int) -> String? = { _ in nil }
    var detail: (Int, Double?) -> String? = { _, _ in nil }
    var ticks: (Int) -> [Double] = { _ in [] }
    var markers: [String: ReviewTrackMarker] = [:]
    let jump: (Target, Double?) -> Void

    @Environment(\.reviewStyle) private var style
    @Environment(\.localProgress) private var local
    @Environment(\.changeMovement) private var movement

    var body: some View {
        if map.stops.indices.contains(index) {
            let stop = map.stops[index]
            let name = displayPath(index) ??
                (map.unit == .file ? (stop.title as NSString).lastPathComponent : stop.title)
            let currentDetail = detail(index, nil)
            let within = map.localPosition(index, fraction: fraction)
            let percent = within.formatted(.percent.precision(.fractionLength(0)))
            let distance = map.distance(index, percent: percent)
            let count = markers[stop.group]?.focusCount ?? 0
            let focus = count == 1 ? "1 focus area" : "\(count) focus areas"
            let position = position(index, count > 0 ? focus : currentDetail)
            let title = ReviewStripMenu(
                map: map,
                name: name,
                position: position,
                distance: distance,
                label: { label($0, nil) },
                jump: { jump($0, nil) },
            )
            let track = ReviewTrack(
                map: map,
                index: index,
                fraction: within,
                ticks: map.unit == .file ? ticks(index) : map.sectionTicks(index),
                local: local,
                accessibilityValue: [label(index, currentDetail), distance, local?.counts]
                    .compactMap(\.self).joined(separator: " · "),
                adjust: { action($0)?() },
                markers: markers,
                label: { label($0, detail($0, $1)) },
                jump: jump,
            )
            let arrows = ReviewArrows(previous: action(-1), next: action(1))
            StripLayout(
                title: title,
                track: track,
                arrows: arrows,
                unit: map.unit,
                stops: map.groups.count,
            )
            .padding(.horizontal, style.diff.margin)
            .font(ReviewFont.subheadline)
            .tint(.primary)
            .background(style.deck.surface)
        }
    }

    private func position(_ i: Int, _ detail: String?) -> String {
        [map.position(i), detail].compactMap(\.self).joined(separator: " · ")
    }

    private func label(_ i: Int, _ detail: String?) -> String {
        let stop = map.stops[i]
        let position = position(i, detail)
        return [
            displayPath(i) ?? stop.title,
            position,
            i < map.fileOffset ? nil : local?.status(stop.group),
        ]
        .compactMap(\.self).joined(separator: " · ")
    }

    private func action(_ delta: Int) -> (@MainActor () -> Void)? {
        if let movement {
            return delta > 0 ? movement.next : movement.previous
        }
        guard map.stops.indices.contains(index + delta) else { return nil }
        return { jump(map.stops[index + delta].id, nil) }
    }
}

private struct StripLayout<Target: Hashable, Title: View, Track: View>: View {
    let title: Title
    let track: Track
    let arrows: ReviewArrows
    let unit: ReviewMap<Target>.Unit
    let stops: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // Only the window and the review size should pick a layout. A long
            // filename or a newly loaded change count must not move the diff.
            if unit == .page || stops <= 4, !style.strip.largeText {
                HStack(spacing: style.strip.inlineSpacing) {
                    title.frame(width: style.strip.titleWidth)
                    let width = style.strip.minimumWidth(for: stops)
                    track
                        .frame(minWidth: width, idealWidth: width)
                    arrows
                }
            }
            VStack(spacing: 0) {
                HStack(spacing: style.strip.inlineSpacing) {
                    title
                    arrows
                }
                .padding(.vertical, style.strip.titleInset)
                Divider()
                track
            }
        }
    }
}

private struct ReviewArrows: View {
    let previous: (@MainActor () -> Void)?
    let next: (@MainActor () -> Void)?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: 0) {
            Button { previous?() } label: {
                Label("Previous", systemSymbol: .chevronUp)
                    .frame(minWidth: style.strip.target, minHeight: style.strip.target)
                    .contentShape(Rectangle())
            }.disabled(previous == nil)
            Button { next?() } label: {
                Label("Next", systemSymbol: .chevronDown)
                    .frame(minWidth: style.strip.target, minHeight: style.strip.target)
                    .contentShape(Rectangle())
            }.disabled(next == nil)
        }
        .font(style.strip.arrowFont)
        .overlay { Capsule().strokeBorder(style.deck.edgeInk, lineWidth: style.deck.keyline) }
        .labelStyle(.iconOnly)
        .fixedSize()
        .buttonStyle(.plain)
    }
}

#if DEBUG
    #Preview("Review position") { ProgressExample() }
#endif
