import Observation
import SwiftUI

/// The two measurements arrive independently. Keep scroll samples out of
/// observation so only moving to a different displayed stay redraws the marks.
@MainActor @Observable
final class TimelineReading {
    struct Card: Equatable {
        let stay: RegionStint
        let bounds: CGRect
    }

    @ObservationIgnored private var cards: [Card] = []
    @ObservationIgnored private var midpoint: CGFloat?
    private(set) var current: RegionStint?

    nonisolated static func midpoint(in geometry: ScrollGeometry) -> CGFloat? {
        let insets = geometry.contentInsets
        let height = geometry.containerSize.height - insets.top - insets.bottom
        guard height > 0 else { return nil }
        return geometry.contentOffset.y + insets.top + height / 2
    }

    func updateCards(_ cards: [Card]) {
        self.cards = cards
        resolve()
    }

    func updateMidpoint(_ midpoint: CGFloat?) {
        self.midpoint = midpoint
        resolve()
    }

    func reset() {
        midpoint = nil
        updateCards([])
    }

    private func resolve() {
        let next = midpoint.flatMap { y in
            cards.first { $0.bounds.minY <= y && y < $0.bounds.maxY }?.stay
        }
        if next != current {
            current = next
        }
    }
}

extension EnvironmentValues {
    @Entry var timelineReading: TimelineReading?
}

struct TimelineCardFrames: PreferenceKey {
    typealias RowID = PresenceTimelineList.RowID
    static let defaultValue: [RowID: Anchor<CGRect>] = [:]

    static func reduce(
        value: inout [RowID: Anchor<CGRect>],
        nextValue: () -> [RowID: Anchor<CGRect>],
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Resolve in scroll-content coordinates. A change to the end date can
/// leave both the row ID and its measured bounds unchanged.
struct TimelineCardMeasurement: View {
    let items: [PresenceTimelineRows.Item]
    let anchors: TimelineCardFrames.Value
    let reading: TimelineReading

    var body: some View {
        GeometryReader { proxy in
            let cards = items.compactMap { item -> TimelineReading.Card? in
                guard case let .recorded(.stay(stay)) = item,
                      let anchor = anchors[item.id] else { return nil }
                return TimelineReading.Card(stay: stay, bounds: proxy[anchor])
            }
            Color.clear.onChange(of: cards, initial: true) { reading.updateCards(cards) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Replace the old geometry immediately. Only the emphasis of the new
/// mark changes, so a jump can't sweep a bracket over unrelated dates.
struct TimelineReadingAccent<Content: View>: View {
    let stay: RegionStint?
    @ViewBuilder let content: (RegionStint) -> Content
    @Environment(\.stylesheet) private var stylesheet
    @MotionIsStatic private var isStatic

    var body: some View {
        ZStack {
            // Preserve the proposal across a gap. The new mark should only
            // gain opacity, never grow out from the middle of the ribbon.
            Color.clear
            if let stay {
                content(stay)
                    .id(stay)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
            }
        }
        .animation(isStatic ? nil : stylesheet.timeline.reading.animation, value: stay)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Reading a stay") {
        PresenceTimelineList(report: PreviewSupport.loadedYearReportModelWithEstimatedTimeHidden())
            .whereBroadwayRoot()
    }
#endif
