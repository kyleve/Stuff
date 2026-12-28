import SFSafeSymbols
import SwiftUI

struct ZoomableReviewTrack<Target: Hashable>: View {
    let track: ReviewTrack<Target>
    @Environment(\.reviewStyle) private var style
    @State private var selection: Selection?

    private struct Selection {
        let source: ReviewMap<Target>
        let range: Range<Int>
    }

    private var zoom: Range<Int>? {
        guard let selection, selection.source == track.map else { return nil }
        return selection.range
    }

    @State private var capacity = 4

    var body: some View {
        let window = ReviewTrackWindow(
            map: track.map,
            index: track.index,
            zoom: zoom,
            capacity: capacity,
        )
        VStack(spacing: 0) {
            ReviewTrackHeader(title: title, zoomed: zoom != nil, toggle: toggle)
            ReviewTrackPlot(track: track, window: window, zoom: select, subset: zoom)
            ReviewTrackCaption(map: track.map, local: track.local, subset: zoom).equatable()
        }
        .onGeometryChange(for: Int.self, of: { style.strip.fileCapacity($0.size.width) }) {
            capacity = $0
        }
        .onChange(of: track.map) { selection = nil }
        .onChange(of: track.index) {
            if let zoom, !zoom.contains(track.index) {
                selection = nil
            }
        }
    }

    private var title: String {
        guard let zoom else { return "Review map" }
        return track.map.rangeTitle(zoom)
    }

    private func select(_ range: Range<Int>) {
        selection = Selection(source: track.map, range: range)
    }

    private func toggle() {
        if zoom != nil {
            selection = nil
        } else {
            select(ReviewTrackWindow.nearby(map: track.map, index: track.index, capacity: capacity))
        }
    }
}

private struct ReviewTrackHeader: View {
    let title: String
    let zoomed: Bool
    let toggle: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.strip.labelGap) {
            Text(verbatim: title)
                .font(ReviewFont.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(style.deck.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button(action: toggle) {
                ZoomControlLabel(zoomed: zoomed)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ZoomControlLabel: View {
    let zoomed: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let title = zoomed ? "All files" : "Zoom here"
        let icon: SFSymbol = zoomed ? .minusMagnifyingglass : .plusMagnifyingglass
        ViewThatFits(in: .horizontal) {
            Label(title, systemSymbol: icon).fixedSize()
            Label(title, systemSymbol: icon).labelStyle(.iconOnly)
        }
        .font(ReviewFont.subheadline.weight(.semibold))
        .foregroundStyle(style.strip.pin)
        .padding(.horizontal, style.strip.inlineSpacing)
        .padding(.vertical, style.strip.labelGap)
        .background(style.deck.soft, in: Capsule())
        .frame(minWidth: style.strip.target, minHeight: style.strip.target)
        .contentShape(.rect)
    }
}

extension ReviewMap {
    func rangeTitle(_ range: Range<Int>) -> String {
        let start = range.lowerBound + 1 - fileOffset
        let end = range.upperBound - fileOffset
        return "Files \(start)–\(end) of \(stops.count - fileOffset)"
    }
}
