import MrReviewAPI
import SwiftUI

struct ReviewTrack<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let index: Int
    let fraction: Double
    let files: [String: ProgressFile]
    let local: LocalProgress?
    let ticks: [Double]
    let label: (Int, Double) -> String
    let jump: (Target, Double?) -> Void

    @Environment(\.reviewStyle) private var style
    @GestureState private var drag: Double?
    @State private var hover: Double?
    @State private var choices: [Choice] = []
    @State private var choosing = false

    private struct Choice: Identifiable {
        let id: Target
        let fraction: Double
        let label: String
    }

    var body: some View {
        GeometryReader { area in
            ReviewTrackDrawing(
                map: map,
                index: index,
                fraction: fraction,
                files: files,
                local: local,
                ticks: ticks,
                preview: drag ?? hover,
            )
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                    case let .active(point): hover = point.x / max(1, area.size.width)
                    case .ended: hover = nil
                }
            }
            .gesture(scrub(area.size))
        }
        .frame(height: style.strip.target)
        // Keep the title and the track fixed while scrubbing across longer paths.
        .overlay(alignment: .bottom) {
            if let x = drag ?? hover, (0 ... 1).contains(x), let i = map.index(x) {
                let group = map.groups[map.groupIndex[i]]
                let percent = map.fraction(x, in: group)
                    .formatted(.percent.precision(.fractionLength(0)))
                ReviewDestinationPreview(
                    title: label(i, map.fraction(x, in: i ..< i + 1)),
                    progress: percent + (map.unit == .file ? " through file" : " through page"),
                )
                .alignmentGuide(.bottom) { $0[.top] }
                .allowsHitTesting(false)
            }
        }
        .confirmationDialog("Choose a destination", isPresented: $choosing) {
            ForEach(choices) { choice in
                Button(choice.label) { jump(choice.id, choice.fraction) }
            }
        }
    }

    private func scrub(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($drag) { value, state, _ in
                state = value.location.x / max(1, size.width)
            }
            .onEnded { value in
                hover = nil
                guard size.width > 0, abs(value.location.y - size.height / 2) < size.height,
                      (0 ... size.width).contains(value.location.x) else { return }
                let x = value.location.x / size.width
                let hits = map.candidates(x, width: size.width)
                if hits.count == 1, let i = hits.first {
                    jump(map.stops[i].id, map.fraction(x, in: i ..< i + 1))
                } else if hits.count > 1 {
                    choices = hits.map { i in
                        let fraction = map.fraction(x, in: i ..< i + 1)
                        return Choice(
                            id: map.stops[i].id,
                            fraction: fraction,
                            label: label(i, fraction),
                        )
                    }
                    choosing = true
                }
            }
    }
}

private struct ReviewDestinationPreview: View {
    let title: String
    let progress: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: title).font(.subheadline).lineLimit(4).truncationMode(.middle)
            Text(verbatim: progress).font(.caption).foregroundStyle(.secondary)
        }
        .padding(style.strip.previewInset)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: style.strip.previewInset))
        .fixedSize(horizontal: false, vertical: true)
    }
}
