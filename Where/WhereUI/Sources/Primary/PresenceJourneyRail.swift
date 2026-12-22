import SFSafeSymbols
import SwiftUI

/// The continuous route beside a timeline row: a region-tinted line passing
/// through an emoji marker, trimmed at the first and last stops.
struct PresenceJourneyRail: View {
    let tint: Color
    enum Marker {
        case region(String)
        case flight
    }

    let marker: Marker
    let isFirst: Bool
    let isLast: Bool
    var recordedStay: RegionStint?

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.timelineReading) private var reading

    var body: some View {
        let timeline = stylesheet.timeline
        let rail = timeline.rail

        ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let nodeRadius = rail.nodeSize / 2

                if !isFirst {
                    var incoming = Path()
                    incoming.move(to: CGPoint(x: center.x, y: 0))
                    incoming.addLine(to: CGPoint(x: center.x, y: center.y - nodeRadius))
                    context.stroke(
                        incoming,
                        with: .color(tint),
                        lineWidth: rail.lineWidth,
                    )
                }

                if !isLast {
                    var outgoing = Path()
                    outgoing.move(to: CGPoint(x: center.x, y: center.y + nodeRadius))
                    outgoing.addLine(to: CGPoint(x: center.x, y: size.height))
                    context.stroke(
                        outgoing,
                        with: .color(tint),
                        lineWidth: rail.lineWidth,
                    )
                }
            }

            PresenceJourneyMarker(tint: tint, marker: marker, timeline: timeline)
                .overlay {
                    if let recordedStay, let reading {
                        ReadingRing(stay: recordedStay, reading: reading, tint: tint)
                    }
                }
        }
        .frame(width: rail.nodeSize)
        .accessibilityHidden(true)
    }
}

private struct ReadingRing: View {
    let stay: RegionStint
    let reading: TimelineReading
    let tint: Color
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let active = reading.current == stay
        let width = stylesheet.timeline.reading.nodeStrokeWidth
        TimelineReadingAccent(stay: active ? stay : nil) { _ in
            Circle().stroke(tint, lineWidth: width)
        }
    }
}

private struct PresenceJourneyMarker: View {
    let tint: Color
    let marker: PresenceJourneyRail.Marker
    let timeline: WhereStylesheet.TimelineStyle

    var body: some View {
        let rail = timeline.rail
        ZStack {
            Circle()
                .fill(tint.opacity(rail.nodeFillOpacity))
            Circle()
                .stroke(tint, lineWidth: rail.nodeStrokeWidth)
            switch marker {
                case let .region(emoji): Text(emoji).font(rail.nodeEmojiFont)
                case .flight:
                    Image(systemSymbol: .airplane).font(timeline.flight.iconFont)
                        .foregroundStyle(tint)
            }
        }
        .frame(width: rail.nodeSize, height: rail.nodeSize)
    }
}

#if DEBUG
    #Preview {
        PresenceJourneyRail(tint: .orange, marker: .region("🌴"), isFirst: false, isLast: false)
            .frame(height: 120)
            .padding()
            .whereBroadwayRoot()
    }
#endif
