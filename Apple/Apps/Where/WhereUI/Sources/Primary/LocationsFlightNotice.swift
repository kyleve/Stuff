import SwiftUI
import WhereCore

/// Keeps the flight link and its destination behind one small value boundary.
struct LocationsFlightNotice: View {
    let report: YearReportModel
    var openReview: ((GPSCorrectionReview) -> Void)?
    @Environment(\.stylesheet.flightStatus) private var style

    var body: some View {
        if let notice = report.liveFlightNotice {
            LocationsFlightLink(
                report: report,
                review: notice.review,
                journey: notice.journey,
                openReview: openReview,
            )
            .buttonStyle(CardSurfaceButtonStyle(
                surface: style.surface,
                tint: style.ink,
                shape: style.shape,
            ))
            .accessibilityHint(String(localized: .flightStatusOpenReview))
            .zIndex(1)
            .id(notice.journey.id)
            .transition(FlightBannerTransition(motion: style.motion))
        }
    }
}

/// A ScrollView animates its anchor separately from the layout inside it.
/// Apply the same animation to both so the cards don't jump on removal.
struct LocationsFlightNoticeAnimation: ViewModifier {
    let report: YearReportModel
    @Environment(\.stylesheet.flightStatus.motion) private var motion

    func body(content: Content) -> some View {
        let id = report.liveFlightNotice?.journey.id
        content.animation(motion.layoutAnimation(showing: id != nil), value: id)
    }
}

private struct LocationsFlightLink: View {
    let report: YearReportModel
    let review: GPSCorrectionReview
    let journey: FlightJourney
    let openReview: ((GPSCorrectionReview) -> Void)?

    var body: some View {
        let banner = FlightStatusBanner(
            review: review,
            journey: journey,
        )
        if let openReview {
            Button { openReview(review) } label: { banner }
        } else {
            NavigationLink { FlightDayDetailView(review: review, report: report) } label: { banner }
        }
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            LocationsFlightNotice(report: PreviewSupport
                .flightYearReportModel(state: .flightLikely))
        }
        .whereBroadwayRoot()
    }
#endif
