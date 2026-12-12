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
            let distance = percent + (map.unit == .file ? " through file" : " through page")
            let position = position(index, currentDetail)
            let title = ReviewStripMenu(
                map: map,
                name: name,
                position: position,
                fraction: within,
                ticks: map.unit == .file ? ticks(index) : map.sectionTicks(index),
                percent: percent,
                label: { label($0, nil) },
                jump: { jump($0, nil) },
            )
            let track = ReviewTrack(
                map: map,
                index: index,
                fraction: fraction,
                local: local,
                position: position,
                label: { label($0, detail($0, $1)) },
                jump: jump,
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reading position")
            .accessibilityValue([label(index, currentDetail), distance, local?.counts]
                .compactMap(\.self)
                .joined(separator: " · "))
            .accessibilityAdjustableAction { action($0 == .increment ? 1 : -1)?() }
            let arrows = ReviewArrows(previous: action(-1), next: action(1))
            StripLayout(title: title, track: track, arrows: arrows, stops: map.groups.count)
                .padding(.horizontal, style.reader.inset)
                .font(ReviewFont.subheadline)
                .tint(.primary)
        }
    }

    private func position(_ i: Int, _ detail: String?) -> String {
        [map.position(i), detail].compactMap(\.self).joined(separator: " · ")
    }

    private func label(_ i: Int, _ detail: String?) -> String {
        let stop = map.stops[i]
        let position = position(i, detail)
        return [displayPath(i) ?? stop.title, position, local?.status(stop.group)]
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

private struct StripLayout<Title: View, Track: View>: View {
    let title: Title
    let track: Track
    let arrows: ReviewArrows
    let stops: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            // Only the window and the review size should pick a layout. A long
            // filename or a newly loaded change count must not move the diff.
            if !style.strip.largeText {
                HStack(spacing: style.strip.inlineSpacing) {
                    title.frame(width: style.strip.titleWidth)
                    let width = style.strip.minimumWidth(for: stops)
                    track.frame(minWidth: width, idealWidth: width)
                    arrows
                }
            }
            VStack(spacing: 0) {
                HStack(spacing: style.strip.inlineSpacing) {
                    title
                    arrows
                }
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
        .labelStyle(.iconOnly)
        .fixedSize()
        .background(.quaternary.opacity(0.4), in: Capsule())
    }
}

#if DEBUG
    #Preview("Review position") { ProgressExample() }
#endif
