import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// The standalone card on Locations and Flight Day.
struct FlightStatusBanner: View {
    let review: GPSCorrectionReview
    private let flight: FlightAssessment?

    init(review: GPSCorrectionReview, flight: FlightAssessment? = nil) {
        self.review = review
        self.flight = flight ?? review.flight
    }

    @Environment(\.stylesheet.flightStatus) private var style

    var body: some View {
        let regions = flight.map(review.flightRegions(for:))
        let status = WhereFormat.flightStatus(review.state, flight: flight)
        let title = String(localized: status.title)
        VStack(alignment: .leading, spacing: style.spacing) {
            if let regions {
                FlightBannerHeading(title: title, regions: regions)
                    .font(style.titleFont)
            } else {
                Label(title, systemSymbol: .locationCircle).font(.headline)
            }
            Text(status.explanation)
                .font(style.bodyFont)
                .foregroundStyle(flight == nil ? Color.secondary : style.ink
                    .opacity(style.explanationOpacity))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(flight == nil ? style.driftInset : style.padding)
        .background {
            if let regions {
                FlightBannerSurface(regions: regions.distinctRegions)
            } else {
                RoundedRectangle(cornerRadius: style.driftInset).fill(style.paper)
            }
        }
        .contentShape(style.shape)
        .accessibilityElement(children: .combine)
        .modifier(FlightBannerReveal(hasFlight: flight != nil))
    }
}

extension EnvironmentValues {
    @Entry var flightBannerPhase: TransitionPhase = .identity
}

/// A review can already be visible when its screen mounts, before there is an
/// insertion transaction. Reveal the row or card and its plane together.
struct FlightBannerReveal: ViewModifier {
    let hasFlight: Bool
    @Environment(\.stylesheet.flightStatus.motion) private var motion
    @Environment(\.flightBannerPhase) private var phase
    @MotionIsStatic private var motionIsStatic
    @State private var hasAppeared = false

    func body(content: Content) -> some View {
        let arrived = hasAppeared || motionIsStatic || !hasFlight
        content
            .environment(\.flightBannerPhase, arrived ? phase : .willAppear)
            .opacity(arrived ? 1 : 0)
            .scaleEffect(arrived ? 1 : motion.hiddenScale, anchor: .top)
            .offset(y: arrived ? 0 : -motion.lift)
            .animation(motion.reveal, value: arrived)
            .onAppear { hasAppeared = true }
    }
}

/// Keep the outgoing plane moving inside the disappearing control, while a
/// replacement notice immediately takes over taps and accessibility focus.
struct FlightBannerTransition: Transition {
    let motion: WhereStylesheet.FlightStatusStyle.Motion

    func body(content: Content, phase: TransitionPhase) -> some View {
        let leaving = phase == .didDisappear
        content
            .environment(\.flightBannerPhase, leaving ? .didDisappear : .identity)
            .allowsHitTesting(!leaving)
            .accessibilityHidden(leaving)
            .opacity(leaving ? 0 : 1)
            .scaleEffect(leaving ? motion.hiddenScale : 1, anchor: .top)
            .offset(y: leaving ? -motion.lift : 0)
    }
}

#if DEBUG
    extension FlightStatusBanner: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            for state in FlightReviewPreviewState.allCases {
                whereThemeSnapshot(
                    name: state.rawValue,
                    configurations: state == .uncertainArrival ? .componentRepresentative :
                        .componentLightDark,
                    measurementReadiness: .immediate,
                    prepareForCapture: PreviewSupport.prepareFlightArtwork,
                ) {
                    FlightStatusBanner(
                        review: PreviewSupport.flightReview(state: state),
                    )
                    .padding()
                    .background(.background)
                }
            }
            let mixed = PreviewSupport.mixedFlightReview()
            for review in [mixed, mixed.dismissingProposal()].compactMap(\.self) {
                whereThemeSnapshot(
                    name: review.proposal == nil ? "MixedFlightsDismissed" : "MixedFlights",
                    // Multiple banners have a distinct wrapping and accessibility layout.
                    configurations: review
                        .proposal == nil ? .componentLightDark : .componentRepresentative,
                    measurementReadiness: .immediate,
                    prepareForCapture: PreviewSupport.prepareFlightArtwork,
                ) {
                    VStack {
                        ForEach(review.flights) { flight in
                            FlightStatusBanner(
                                review: review,
                                flight: flight,
                            )
                        }
                    }
                    .padding()
                    .background(.background)
                }
            }
        }
    }

    #Preview {
        FlightStatusBanner.snapshotPreviews
    }
#endif
