import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ReviewStrip<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    var detail: (Int, Double?) -> String? = { _, _ in nil }
    var ticks: (Int) -> [Double] = { _ in [] }
    let jump: (Target, Double?) -> Void

    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewProgress) private var progress
    @Environment(\.localProgress) private var local
    @Environment(\.reviewBar) private var bar
    @Environment(\.changeMovement) private var movement

    var body: some View {
        if map.stops.indices.contains(index) {
            let files = Dictionary(uniqueKeysWithValues: (progress?.files ?? [])
                .map { ($0.id, $0) })
            let stop = map.stops[index]
            let name = map.unit == .file ? (stop.title as NSString).lastPathComponent : stop.title
            let currentDetail = detail(index, nil)
            let counts = local?.counts ?? progress?.counts
            let title = ReviewStripMenu(
                map: map,
                name: name,
                position: position(index, currentDetail),
                label: { label($0, nil, files) },
                jump: { jump($0, nil) },
            )
            let track = ReviewTrack(
                map: map,
                index: index,
                fraction: fraction,
                files: files,
                local: local,
                ticks: ticks(index),
                label: { label($0, detail($0, $1), files) },
                jump: jump,
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reading position")
            .accessibilityValue([label(index, currentDetail, files), counts].compactMap(\.self)
                .joined(separator: " · "))
            .accessibilityAdjustableAction { action($0 == .increment ? 1 : -1)?() }
            let arrows = ReviewArrows(previous: action(-1), next: action(1))
            VStack(spacing: 0) {
                StripLayout(title: title, track: track, arrows: arrows, stops: map.stops.count)
                    .zIndex(1)
                if bar == nil, let counts {
                    Text(counts).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, style.reader.inset)
            .font(.subheadline)
            .tint(.primary)
        }
    }

    private func position(_ i: Int, _ detail: String?) -> String {
        [map.position(i), detail].compactMap(\.self).joined(separator: " · ")
    }

    private func label(_ i: Int, _ detail: String?, _ files: [String: ProgressFile]) -> String {
        let stop = map.stops[i]
        let position = position(i, detail)
        return [stop.title, position, local?.status(stop.group) ?? files[stop.group]?.statusLabel]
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
            HStack(spacing: style.strip.inlineSpacing) {
                title.fixedSize(horizontal: true, vertical: false)
                track.frame(minWidth: style.strip.minimumWidth(for: stops))
                arrows
            }
            VStack(spacing: 0) {
                HStack {
                    title
                    Spacer(minLength: 0)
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
        if previous != nil || next != nil {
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
            }.labelStyle(.iconOnly)
        }
    }
}

#if DEBUG
    #Preview("Review position") { ProgressExample() }
#endif
