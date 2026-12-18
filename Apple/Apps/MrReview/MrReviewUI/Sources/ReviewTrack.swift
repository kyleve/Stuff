import SwiftUI

struct ReviewTrack<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    let ticks: [Double]
    let local: LocalProgress?
    let accessibilityValue: String
    let adjust: (Int) -> Void
    var markers: [String: ReviewTrackMarker] = [:]
    let label: (Int, Double) -> String
    let jump: (Target, Double?) -> Void

    @Environment(\.reviewStyle) private var style

    var body: some View {
        if map.unit == .file, map.stops.count > 4 {
            // Pick the layout before the first frame. A delayed header insertion
            // would move the whole diff after navigation.
            ViewThatFits(in: .horizontal) {
                IndividualTrack(track: self)
                    .frame(minWidth: style.strip.individualWidth(map.stops.count))
                ZoomableReviewTrack(track: self)
            }
        } else {
            IndividualTrack(track: self)
        }
    }
}

private struct IndividualTrack<Target: Hashable>: View {
    let track: ReviewTrack<Target>

    var body: some View {
        VStack(spacing: 0) {
            if track.map.unit == .page {
                ReviewTrackCaption(map: track.map, local: track.local)
            }
            ReviewTrackPlot(
                track: track,
                window: ReviewTrackWindow(map: track.map, index: track.index),
                zoom: { _ in },
            )
            if track.map.unit == .file {
                ReviewTrackCaption(map: track.map, local: track.local)
            }
        }
    }
}

/// Keep the caption in place while the progress snapshot loads. A scroll
/// changes the pin, never the tally for the visible range.
struct ReviewTrackCaption<Target: Hashable>: View, Equatable {
    let map: ReviewMap<Target>
    let local: LocalProgress?
    var subset: Range<Int>?

    var body: some View {
        Text(verbatim: " ").hidden()
            .font(ReviewFont.caption)
            .frame(maxWidth: .infinity)
            .overlay(alignment: map.unit == .file ? .leading : .center) {
                if let local {
                    ReviewLegend(local: local, subset: subset.map {
                        ReviewTrackSummary(map: map, range: $0, local: local, markers: [:])
                    })
                    .font(ReviewFont.caption).monospacedDigit()
                }
            }
            .accessibilityHidden(true)
    }
}
