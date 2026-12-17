import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Shared by the live notice on Locations and the historical correction reviews.
struct FlightStatusBanner: View {
    let review: GPSCorrectionReview
    private let flight: FlightAssessment?

    init(review: GPSCorrectionReview, flight: FlightAssessment? = nil) {
        self.review = review
        self.flight = flight ?? review.flight
    }

    @Environment(\.stylesheet.flightStatus) private var style
    @Environment(\.flightBannerIsLeaving) private var isLeaving
    @MotionIsStatic private var motionIsStatic
    @State private var hasAppeared = false

    var body: some View {
        // A review can already be present when its screen mounts, before there
        // is an insertion transaction. Only the first appearance needs a reveal.
        let regions = flight.map(review.flightRegions(for:))
        let arrived = hasAppeared || motionIsStatic || flight == nil
        VStack(alignment: .leading, spacing: style.spacing) {
            if let regions {
                FlightBannerHeading(
                    title: title,
                    regions: regions,
                    phase: isLeaving ? .didDisappear : (arrived ? .identity : .willAppear),
                )
            } else {
                Label(title, systemSymbol: .locationCircle).font(.headline)
            }
            Text(explanation)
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
        .opacity(arrived ? 1 : 0)
        .scaleEffect(arrived ? 1 : style.motion.hiddenScale, anchor: .top)
        .offset(y: arrived ? 0 : -style.motion.lift)
        .animation(style.motion.reveal, value: arrived)
        .onAppear { hasAppeared = true }
    }

    private var title: String {
        if let flight {
            switch flight.progress {
                case .flightLikely: return String(localized: .flightStatusLikelyTitle)
                case .awaitingArrival: return String(localized: .flightStatusWaitingTitle)
                case let .completed(arrival):
                    if arrival
                        .isTimingUncertain
                    {
                        return String(localized: .flightStatusUncertainTitle)
                    }
            }
        }
        return switch review.state {
            case .pending: String(localized: .flightStatusArrivalTitle)
            case .ready: String(localized: .flightStatusReadyTitle)
            case .completed: String(localized: .flightStatusCompletedTitle)
        }
    }

    private var explanation: String {
        if let flight {
            switch flight.progress {
                case .flightLikely: return String(localized: .flightStatusLikelyDescription)
                case .awaitingArrival: return String(localized: .flightStatusWaitingDescription)
                case let .completed(arrival):
                    if arrival
                        .isTimingUncertain
                    {
                        return String(localized: .flightStatusUncertainDescription)
                    }
            }
        }
        return switch review.state {
            case .pending: String(localized: .flightStatusArrivalDescription)
            case .ready: String(localized: .flightStatusReadyDescription)
            case .completed: String(localized: .flightStatusCompletedDescription)
        }
    }
}

extension EnvironmentValues {
    @Entry fileprivate var flightBannerIsLeaving = false
}

/// Keep the outgoing plane moving inside the disappearing control, while a
/// replacement notice immediately takes over taps and accessibility focus.
struct FlightBannerTransition: Transition {
    let motion: WhereStylesheet.FlightStatusStyle.Motion

    func body(content: Content, phase: TransitionPhase) -> some View {
        let leaving = phase == .didDisappear
        content
            .environment(\.flightBannerIsLeaving, leaving)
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
