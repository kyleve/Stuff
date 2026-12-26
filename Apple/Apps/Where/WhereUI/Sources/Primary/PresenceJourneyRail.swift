import SFSafeSymbols
import SwiftUI

/// The continuous route beside a timeline row: a region-tinted line passing
/// through an emoji marker, trimmed at the first and last stops.
struct PresenceJourneyRail: View {
    let tint: Color
    enum Marker {
        case region(String)
        case flight
        case gap
    }

    let marker: Marker
    let isFirst: Bool
    let isLast: Bool

    @Environment(\.stylesheet) private var stylesheet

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
        }
        .frame(width: rail.nodeSize)
        .accessibilityHidden(true)
    }
}

private struct PresenceJourneyMarker: View {
    let tint: Color
    let marker: PresenceJourneyRail.Marker
    let timeline: WhereStylesheet.TimelineStyle

    var body: some View {
        let rail = timeline.rail
        let fill: Color = switch marker {
            case .region, .flight: tint.opacity(rail.nodeFillOpacity)
            case .gap: .clear
        }
        ZStack {
            Circle().fill(fill)
            Circle()
                .stroke(tint, lineWidth: rail.nodeStrokeWidth)
            switch marker {
                case let .region(emoji): Text(emoji).font(rail.nodeEmojiFont)
                case .flight:
                    Image(systemSymbol: .airplane).font(timeline.flight.iconFont)
                        .foregroundStyle(tint)
                case .gap: EmptyView()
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
