import RegionKit
import SFSafeSymbols
import SwiftUI
import WhereCore

struct FlightBannerHeading: View {
    let title: String
    let regions: GPSCorrectionReview.FlightRegions
    let phase: TransitionPhase

    @Environment(\.stylesheet.flightStatus) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: style.spacing) {
                Text(title).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                FlightBannerRoute(regions: regions, phase: phase)
            }
            VStack(alignment: .leading, spacing: style.spacing) {
                FlightBannerRoute(regions: regions, phase: phase)
                Text(title).lineLimit(nil).fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(style.titleFont)
    }
}

private struct FlightBannerRoute: View {
    let regions: GPSCorrectionReview.FlightRegions
    let phase: TransitionPhase

    @Environment(\.stylesheet.flightStatus.route) private var route

    var body: some View {
        let label = WhereFormat.flightRouteAccessibility(regions)
        HStack(spacing: route.spacing) {
            if label != nil {
                FlightRouteEndpoint(region: regions.departure)
            }
            FlightRouteTrack(phase: phase)
            if label != nil {
                FlightRouteEndpoint(region: regions.arrival)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "")
        .accessibilityHidden(label == nil)
    }
}

private struct FlightRouteEndpoint: View {
    let region: Region?

    @Environment(\.stylesheet.flightStatus.route) private var route
    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        let tint = region.map { regionStyles.style(for: $0).tint } ?? .secondary
        Group {
            if let code = region.flatMap(WhereFormat.flightRegionCode) {
                Text(verbatim: code)
            } else {
                Image(systemSymbol: .questionmark)
            }
        }
        .font(route.endpointFont)
        .frame(minWidth: route.endpointWidth)
        .padding(.horizontal, route.endpointHorizontalInset)
        .padding(.vertical, route.endpointVerticalInset)
        .background(tint.opacity(route.endpointOpacity), in: Capsule())
    }
}

private struct FlightRouteTrack: View {
    let phase: TransitionPhase

    @Environment(\.stylesheet.flightStatus) private var style

    var body: some View {
        let route = style.route
        let motion = style.motion
        HStack(spacing: route.spacing) {
            FlightRouteDashes(route: route)
            Image(systemSymbol: .airplane)
                .font(route.font)
                .rotationEffect(.degrees(phase.isIdentity ? 0 : -motion.planePitch))
                .offset(x: phase.value * motion.planeTravel, y: -phase.value * motion.lift)
                .animation(
                    phase == .didDisappear ? motion.planeDeparture : motion.planeArrival,
                    value: phase,
                )
            FlightRouteDashes(route: route)
        }
        // The plane emerges from beside the departure pill without crossing its label.
        .clipped()
    }
}

private struct FlightRouteDashes: View {
    let route: WhereStylesheet.FlightStatusStyle.Route

    var body: some View {
        HStack(spacing: route.spacing) {
            ForEach(0 ..< route.dashCount, id: \.self) { _ in
                Capsule()
                    .frame(width: route.dashSize.width, height: route.dashSize.height)
                    .opacity(route.dashOpacity)
            }
        }
    }
}

#if DEBUG
    #Preview {
        FlightStatusBanner.snapshotPreviews
    }
#endif
