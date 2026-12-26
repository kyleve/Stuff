import PeriscopeCore
import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

struct ResolutionIssueList: View {
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        List {
            if let error = resolve.loadError {
                Section {
                    Label(error, systemSymbol: .exclamationmarkTriangle)
                }
            }
            ForEach(
                DataIssueCategory.allCases.filter { $0 != .flightDay },
                id: \.self,
            ) { category in
                ResolutionCategorySection(category: category, report: report, resolve: resolve)
            }
            ForEach(resolve.flightMonths) { month in
                ResolutionFlightMonthSection(month: month, report: report, resolve: resolve)
            }
        }
        .refreshable { await report.rescanForIssues() }
        .accessibilityIdentifier("where_resolution_list")
    }
}

private struct ResolutionCategorySection: View {
    let category: DataIssueCategory
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        let issues = issues(in: category)
        if !issues.isEmpty {
            Section {
                ForEach(issues, id: \.id) { issue in
                    IssueRow(issue: issue, report: report, resolve: resolve)
                }
            } header: {
                Label(
                    WhereFormat.resolutionSectionHeader(category),
                    systemSymbol: sectionIcon(category),
                )
            }
        }
    }

    private func issues(in category: DataIssueCategory) -> [any DataIssue] {
        resolve.dataIssues.filter { $0.category == category }
    }

    private func sectionIcon(_ category: DataIssueCategory) -> SFSymbol {
        switch category {
            case .missingDays: .calendarBadgeExclamationmark
            case .borderDrift: .locationCircle
            case .abruptChange: .arrowTriangleSwap
            case .flightDay: .airplane
        }
    }
}

private struct ResolutionFlightMonthSection: View {
    let month: ResolveModel.FlightMonth
    let report: YearReportModel
    let resolve: ResolveModel
    @Environment(\.stylesheet.flightStatus.motion) private var motion

    var body: some View {
        Section {
            ForEach(month.rows) { row in
                switch row {
                    case let .notice(review):
                        FlightReviewLink(
                            review: review,
                            journeys: resolve.journeys(for: review),
                            report: report,
                        )
                    case let .issue(issue):
                        IssueRow(issue: issue, report: report, resolve: resolve)
                }
            }
        } header: {
            Label(title, systemSymbol: .airplane)
        }
        .animation(motion.layoutAnimation(showing: false), value: noticeIDs)
    }

    /// An actionable issue can replace a banner while retaining the same day ID.
    private var noticeIDs: [FlightJourney.ID] {
        month.rows.compactMap { row in
            switch row {
                case let .notice(review): resolve.journeys(for: review).first?.id
                case .issue: nil
            }
        }
    }

    private var title: String {
        let calendar = report.calendar
        return WhereFormat.calendarMonthAndYear(
            month.id.startOfDay(in: calendar),
            calendar: calendar,
        )
    }
}

private struct FlightReviewLink: View {
    let review: GPSCorrectionReview
    let journeys: [FlightJourney]
    let report: YearReportModel
    @Environment(\.stylesheet.flightStatus.motion) private var motion

    var body: some View {
        let journey = journeys.first
        let status = WhereFormat.flightStatus(review, journey: journey)
        NavigationLink(value: ResolutionReviewRoute.review(review, journeys: journeys)) {
            ResolutionIssueLabel(
                title: WhereFormat.resolutionReviewDate(review.day.day, calendar: report.calendar),
                subtitle: String(localized: status.title),
                route: journey.map(review.flightRegions(for:)),
            )
            .modifier(FlightBannerReveal(hasFlight: journey != nil))
            .id(journey?.id)
            .transition(FlightBannerTransition(motion: motion))
        }
    }
}

private struct IssueRow: View {
    let issue: any DataIssue
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        IssueLink(issue: issue, report: report, resolve: resolve)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                if issue.isDismissible {
                    DismissIssueButton(issue: issue, resolve: resolve)
                }
            }
    }
}

private struct IssueLink: View {
    let issue: any DataIssue
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        let label = ResolutionIssueLabel(title: title, subtitle: subtitle)
        switch issue.resolution {
            case let .backfill(range):
                NavigationLink {
                    ManualDayView(report: report, mode: .add(prefill: range))
                } label: { label }
            case .markTravelDay:
                NavigationLink {
                    AbruptChangeDetailView(issue: issue, report: report, resolve: resolve)
                } label: { label }
            case let .correctSamples(proposal):
                NavigationLink(value: route(for: proposal)) { label }
        }
    }

    private func route(for proposal: SampleCorrectionProposal) -> ResolutionReviewRoute {
        guard let review = resolve.review(for: issue) else {
            return .missing(id: issue.id, day: proposal.day)
        }
        return .review(review, journeys: resolve.journeys(for: review))
    }

    private var title: String {
        switch issue.resolution {
            case let .backfill(range):
                DateRangeFormatting.abbreviated(start: range.start, end: range.end)
            case let .markTravelDay(earlier, later, _):
                WhereFormat.resolutionAbruptRowTitle(
                    earlier: earlier.regions,
                    later: later.regions,
                )
            case let .correctSamples(proposal):
                WhereFormat.resolutionReviewDate(proposal.day.day, calendar: report.calendar)
        }
    }

    private var subtitle: String? {
        switch issue.resolution {
            case let .backfill(range):
                WhereFormat.dayCount(range.dayCount)
            case let .markTravelDay(_, later, _):
                later.displayDate.formatted(.dateTime.month(.abbreviated).day().year())
            case .correctSamples:
                String(localized: .flightStatusReadyTitle)
        }
    }
}

private struct ResolutionIssueLabel: View {
    @Environment(\.stylesheet) private var stylesheet
    let title: String
    let subtitle: String?
    var route: GPSCorrectionReview.FlightRegions?

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.xxSmall) {
            if let route {
                FlightBannerHeading(title: title, regions: route)
            } else {
                Text(title)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.headline)
        .padding(.vertical, stylesheet.spacing.xSmall)
    }
}

private struct DismissIssueButton: View {
    let issue: any DataIssue
    let resolve: ResolveModel

    var body: some View {
        Button(role: .destructive) {
            Task { await resolve.dismiss(issue) }
        } label: {
            Label(String(localized: .resolutionDismiss), systemSymbol: .xmark)
        }
    }
}

/// Keep the original day mounted even if a scan removes the row during a save.
/// The detail owns subsequent scan updates and any outstanding write.
enum ResolutionReviewRoute: Hashable {
    case review(GPSCorrectionReview, journeys: [FlightJourney])
    case missing(id: DataIssueID, day: DayPresence)

    private var id: DataIssueID {
        switch self {
            case let .review(review, _): review.id
            case let .missing(id, _): id
        }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct ResolutionReviewDestination: View {
    let route: ResolutionReviewRoute
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        switch route {
            case let .review(review, journeys):
                let scan = resolve.latestScan
                let current = scan?.reviews.first { $0.id == review.id }
                FlightDayDetailView(
                    review: current ?? review,
                    journeys: current.flatMap { scan?.journeys(for: $0) } ?? journeys,
                    report: report,
                )
            case let .missing(_, day):
                MissingFlightReview(day: day, report: report)
        }
    }
}

private struct MissingFlightReview: View {
    let day: DayPresence
    let report: YearReportModel

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: .commonLoadErrorTitle), systemSymbol: .infoCircle)
        } description: {
            Text(String(localized: .flightReviewUnavailable))
        } actions: {
            NavigationLink(String(localized: .flightReviewManualEdit)) {
                DayRelabelView(day: day, report: report)
            }
        }
    }
}

#if DEBUG
    #Preview { ResolutionView.snapshotPreviews }
#endif
