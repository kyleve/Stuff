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
                        FlightReviewLink(review: review, report: report, resolve: resolve)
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
    private var noticeIDs: [FlightAssessment.ID] {
        month.rows.compactMap { row in
            switch row {
                case let .notice(review): review.flight?.id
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
    let report: YearReportModel
    let resolve: ResolveModel
    @Environment(\.stylesheet.flightStatus.motion) private var motion

    var body: some View {
        let flight = review.flight
        let status = WhereFormat.flightStatus(review.state, flight: flight)
        NavigationLink {
            FlightDayDetailView(review: review, report: report)
                .environment(\.resolutionAction, resolve.stamp?.action(for: review.id))
        } label: {
            ResolutionIssueLabel(
                title: WhereFormat.resolutionReviewDate(review.day.day, calendar: report.calendar),
                subtitle: String(localized: status.title),
                route: flight.map(review.flightRegions(for:)),
            )
            .modifier(FlightBannerReveal(hasFlight: flight != nil))
            .id(flight?.id)
            .transition(FlightBannerTransition(motion: motion))
        }
    }
}

private struct IssueRow: View {
    let issue: any DataIssue
    let report: YearReportModel
    let resolve: ResolveModel

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        NavigationLink {
            ResolutionIssueDestination(issue: issue, report: report, resolve: resolve)
                .environment(\.resolutionAction, resolve.stamp?.action(for: issue.id))
        } label: {
            ResolutionIssueLabel(title: title, subtitle: subtitle)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if issue.isDismissible {
                DismissIssueButton(issue: issue, resolve: resolve)
            }
        }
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
            let submission = resolve.stamp?.action(for: issue.id).submit()
            Task { await resolve.dismiss(issue, submission: submission) }
        } label: {
            Label(String(localized: .resolutionDismiss), systemSymbol: .xmark)
        }
    }
}

private struct ResolutionIssueDestination: View {
    let issue: any DataIssue
    let report: YearReportModel
    let resolve: ResolveModel

    var body: some View {
        switch issue.resolution {
            case let .backfill(range):
                ManualDayView(report: report, mode: .add(prefill: range))
            case .markTravelDay:
                AbruptChangeDetailView(issue: issue, report: report, resolve: resolve)
            case let .correctSamples(proposal):
                if let review = resolve.review(for: issue) {
                    FlightDayDetailView(review: review, report: report)
                } else {
                    MissingFlightReview(day: proposal.day, report: report)
                }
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
