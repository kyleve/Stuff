import Foundation
import RegionKit
import WhereCore
import WherePresentation

/// Formatting and presentation helpers that compose Xcode's generated String
/// Catalog symbols (`LocalizedStringResource`) with runtime values — counts,
/// years, region names, enum cases.
///
/// Simple one-to-one strings are referenced through their generated symbols
/// directly at the call site (`Text(.tabYear)`, `String(localized: .commonOk)`);
/// only strings that need composition, pluralization, a `switch`, or non-catalog
/// number/coordinate formatting live here. Every catalog lookup below goes
/// through a generated symbol, so a removed or renamed key is a compile error.
enum WhereFormat {
    // MARK: Numbers & measurements (non-catalog)

    /// Year without a grouping separator ("2026", not "2,026").
    static func yearText(_ year: Int) -> String {
        year.formatted(.number.grouping(.never))
    }

    /// A "37.77490, -122.41940"-style coordinate label. No catalog entry is
    /// needed; the number style is locale-driven, like `driftThresholdLabel`.
    static func auditCoordinate(latitude: Double, longitude: Double) -> String {
        let lat = latitude.formatted(.number.precision(.fractionLength(5)))
        let lon = longitude.formatted(.number.precision(.fractionLength(5)))
        return "\(lat), \(lon)"
    }

    static func recordedFlightCoordinate(_ coordinate: Coordinate) -> String {
        String(localized: .flightReviewPointCoordinates(auditCoordinate(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
        )))
    }

    /// A localized "10 km"-style label for a drift-threshold preset, kept in
    /// kilometers (`.asProvided`, no conversion). Locale-driven, no catalog entry.
    static func driftThresholdLabel(kilometers: Int) -> String {
        Measurement(value: Double(kilometers), unit: UnitLength.kilometers)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided))
    }

    static func flightNoticeDurationLabel(_ duration: FlightNoticeDuration) -> String {
        Duration.seconds(duration.timeInterval).formatted(.units(allowed: [.hours], width: .wide))
    }

    /// US and Canadian subdivision IDs include the two-letter postal abbreviation.
    struct SubdivisionCode {
        let country: String
        let subdivision: String

        init?(_ region: Region) {
            let parts = region.rawValue.split(separator: "-", maxSplits: 1)
            guard parts.count == 2, parts[0] == "us" || parts[0] == "ca", parts[1].count == 2
            else { return nil }
            country = parts[0].uppercased()
            subdivision = String(parts[1])
        }
    }

    static func flightRegionCode(_ region: Region) -> String? {
        guard let node = RegionCatalog.shared.node(for: region) else { return nil }
        switch node.kind {
            case .country:
                let code = node.id.rawValue.uppercased()
                return code.wholeMatch(of: #/[A-Z]{2}/#) == nil ? nil : code
            case .state, .federalDistrict, .territory, .province:
                return SubdivisionCode(region)?.subdivision
        }
    }

    /// Recorded sensor context with its reported uncertainty. Invalid values
    /// have no presentable measurement; neither value supplies arrival status.
    static func recordedFlightSpeed(_ speed: LocationMotion.Speed?) -> String? {
        guard let speed,
              speed.metersPerSecond.isFinite, speed.metersPerSecond >= 0,
              speed.accuracyMetersPerSecond.isFinite,
              speed.accuracyMetersPerSecond >= 0 else { return nil }
        let value = Measurement(value: speed.metersPerSecond, unit: UnitSpeed.metersPerSecond)
            .formatted(.measurement(width: .abbreviated, usage: .general))
        let uncertainty = Measurement(
            value: speed.accuracyMetersPerSecond,
            unit: UnitSpeed.metersPerSecond,
        )
        .formatted(.measurement(width: .abbreviated, usage: .general))
        return String(localized: .flightReviewRecordedSpeed(value, uncertainty))
    }

    static func recordedFlightAltitude(_ altitude: LocationMotion.Altitude?) -> String? {
        guard let altitude,
              altitude.meters.isFinite,
              altitude.accuracyMeters.isFinite, altitude.accuracyMeters > 0 else { return nil }
        let value = Measurement(value: altitude.meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .general))
        let uncertainty = Measurement(value: altitude.accuracyMeters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .general))
        return String(localized: .flightReviewRecordedAltitude(value, uncertainty))
    }

    // MARK: Counts

    /// "1 day" / "5 days" — with the count rendered.
    static func dayCount(_ count: Int) -> String {
        WherePresenceFormat.dayCount(count)
    }

    /// Exact estimates keep ordinary pluralization; flexible estimates retain both bounds.
    static func dayCount(_ bounds: DayBounds) -> String {
        guard !bounds.isExact else { return dayCount(bounds.lower) }
        return String(localized: .forecastRangeDays(
            bounds.lower.formatted(),
            bounds.upper.formatted(),
        ))
    }

    static func forecastPercentage(_ bounds: DayBounds, year: Int) -> String {
        let length = Calendar(identifier: .gregorian).dayCount(ofYear: year)
        let lower = (Double(bounds.lower) / Double(length))
            .formatted(.percent.precision(.fractionLength(1)))
        guard !bounds.isExact else { return String(localized: .forecastPercent(lower)) }
        let upper = (Double(bounds.upper) / Double(length))
            .formatted(.percent.precision(.fractionLength(1)))
        return String(localized: .forecastRangePercent(lower, upper))
    }

    static func plannedStayDuration(_ days: DayBounds) -> String {
        if days.isExact {
            return String(localized: .plannedStayEditorDuration(
                String(localized: .plannedStayEditorNights(days.lower - 1)),
                String(localized: .plannedStayEditorCalendarDays(days.lower)),
            ))
        }
        return String(localized: .plannedStayEditorDurationRange(
            (days.lower - 1).formatted(),
            (days.upper - 1).formatted(),
            days.lower.formatted(),
            days.upper.formatted(),
        ))
    }

    static func plannedStayWindow(_ window: PlannedStay.DateWindow, calendar: Calendar) -> String {
        let format = Date.FormatStyle(
            date: .abbreviated,
            time: .omitted,
            calendar: calendar,
            timeZone: calendar.timeZone,
        )
        let earliest = window.earliest.startOfDay(in: calendar).formatted(format)
        guard !window.isExact else { return earliest }
        let latest = window.latest.startOfDay(in: calendar).formatted(format)
        return String(localized: .planningDateWindowRange(earliest, latest))
    }

    static func planningMembership(_ membership: PlanningDayPresence.Membership) -> String {
        switch membership {
            case .planned(.certain): String(localized: .planningCalendarPlanned)
            case .planned(.possible): String(localized: .planningCalendarPossible)
            case .homeAssumed(.certain): String(localized: .planningCalendarHome)
            case .homeAssumed(.possible): String(localized: .planningCalendarPossibleHome)
        }
    }

    static func locationForecastEstimate(region: Region, days: DayBounds) -> AttributedString {
        AttributedString(localized: .locationForecastEstimate(region.localizedName, dayCount(days)))
    }

    static func regionDaysEstimatedAccessibility(
        region: String,
        recordedDays: Int,
        estimatedDays: DayBounds,
    ) -> String {
        String(localized: .commonRegionDaysEstimatedAccessibility(
            region,
            dayCount(recordedDays),
            dayCount(estimatedDays),
        ))
    }

    /// "day" / "days" — the bare unit, when the count is shown separately.
    static func dayUnit(_ count: Int) -> String {
        count == 1 ? String(localized: .commonDay) : String(localized: .commonDays)
    }

    static func missingBannerCompact(count: Int) -> String {
        count == 1
            ? String(localized: .missingBannerCompactOne)
            : String(localized: .missingBannerCompactOther(count))
    }

    static func manualRangeFooter(count: Int) -> String {
        String(localized: .manualRangeFooter(count))
    }

    static func locationForecastEstimate(region: Region, days: Int) -> AttributedString {
        AttributedString(localized: .locationForecastEstimate(
            region.localizedName,
            dayCount(days),
        ))
    }

    static func locationForecastElapsed(days: Int) -> String {
        String(localized: .locationForecastElapsed(dayCount(days)))
    }

    static func locationForecastBasis(yearToDateDays: Int) -> String {
        String(localized: .locationForecastBasis(dayCount(yearToDateDays)))
    }

    static func locationForecastPlan(through day: CalendarDay) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = day.startOfDay(in: calendar)
        return String(localized: .locationForecastPlan(
            date.formatted(.dateTime.month(.wide).day().year()),
        ))
    }

    static func plannedStayOutsideLocation(
        region: Region,
        driftThreshold: DriftThreshold,
    ) -> String {
        String(localized: .locationForecastEditorLocationOutside(
            region.localizedName,
            driftThresholdLabel(kilometers: driftThreshold.rawValue / 1000),
        ))
    }

    static func locationCardEstimatedDays(_ days: Int) -> String {
        String(localized: .locationCardEstimatedDays(dayCount(days)))
    }

    static func locationsPlanningAssign(region: Region) -> String {
        String(localized: .locationsPlanningAssign(region.localizedName))
    }

    static func locationsPlanningEdit(region: Region) -> String {
        String(localized: .locationsPlanningEdit(region.localizedName))
    }

    static func locationsPlanningCurrentValue(region: Region) -> String {
        String(localized: .locationsPlanningCurrentValue(region.localizedName))
    }

    static func settingsBackupImportedMessage(
        samples: Int,
        evidence: Int,
        manualDays: Int,
        dismissedIssues: Int,
        trackedRegions: Int,
    ) -> String {
        String(localized: .settingsBackupImportedMessage(
            samples,
            evidence,
            manualDays,
            dismissedIssues,
            trackedRegions,
        ))
    }

    static func settingsBackupImportedMessage(
        _ summary: BackupCoordinator.ImportSummary,
    ) -> String {
        settingsBackupImportedMessage(
            samples: summary.sampleCount,
            evidence: summary.evidenceCount,
            manualDays: summary.manualDayCount,
            dismissedIssues: summary.dismissedIssueCount,
            trackedRegions: summary.trackedRegionCount,
        )
    }

    /// A committed import is not retryable: pair its preserved summary with
    /// recovery guidance that cannot be mistaken for a rolled-back failure.
    static func backupImportCleanupMessage(
        _ summary: BackupCoordinator.ImportSummary,
    ) -> String {
        String(localized: .backupImportCleanupMessage(
            settingsBackupImportedMessage(summary),
        ))
    }

    /// A later onboarding step cannot roll back an import that already committed. Preserve the
    /// summary while directing the user to resume setup instead of applying the archive again.
    static func backupImportSetupMessage(
        _ summary: BackupCoordinator.ImportSummary,
    ) -> String {
        String(localized: .backupImportSetupMessage(
            settingsBackupImportedMessage(summary),
        ))
    }

    /// Result of a manual "Find issues now" scan — the current unresolved count,
    /// worded as present state (0 / 1 / many explicit, no catalog plural rule).
    static func settingsFindIssuesResult(count: Int) -> String {
        switch count {
            case 0: String(localized: .settingsFindIssuesResultNone)
            case 1: String(localized: .settingsFindIssuesResultOne)
            default: String(localized: .settingsFindIssuesResultMany(count))
        }
    }

    // MARK: Years

    static func primaryEmptyTitle(year: Int) -> String {
        String(localized: .primaryEmptyTitle(yearText(year)))
    }

    static func elsewhereValue(days: Int, isExpanded: Bool) -> String {
        let state =
            String(localized: isExpanded ? .locationForecastExpanded : .locationForecastCollapsed)
        return String(localized: .primaryElsewhereValue(dayCount(days), state))
    }

    static func primaryElsewhereOnlyDescription(count: Int) -> String {
        String(localized: .primaryElsewhereOnlyDescription(count))
    }

    static func settingsDataErase(year: Int) -> String {
        String(localized: .settingsDataErase(yearText(year)))
    }

    static func settingsDataConfirmMessage(year: Int) -> String {
        String(localized: .settingsDataConfirmMessage(yearText(year)))
    }

    static func settingsDataFooter(year: Int) -> String {
        String(localized: .settingsDataFooter(yearText(year)))
    }

    static func calendarTitle(year: Int) -> String {
        String(localized: .calendarTitle(yearText(year)))
    }

    static func calendarRegionTitle(region: Region, year: Int) -> String {
        String(localized: .calendarRegionTitle(region.localizedName, yearText(year)))
    }

    static func loggedDaysTitle(year: Int) -> String {
        String(localized: .loggedDaysTitle(yearText(year)))
    }

    static func evidenceListTitle(year: Int) -> String {
        String(localized: .evidenceListTitle(yearText(year)))
    }

    // MARK: Regions

    static func secondaryRegionCurrent(regions: String) -> String {
        String(localized: .secondaryRegionCurrent(regions))
    }

    static func regionPickerSelectionCount(selected: Int, max: Int) -> String {
        if selected > max {
            return String(localized: .regionPickerOverflowCount(max, selected))
        }
        return String(localized: .regionPickerSelectionCount(selected, max))
    }

    static func regionPickerAtCapacity(max: Int) -> String {
        String(localized: .regionPickerAtCapacity(max))
    }

    static func regionPickerRegionCount(_ count: Int) -> String {
        String(localized: .regionPickerRegionCount(count))
    }

    static func regionPickerRemoveSelection(_ region: Region) -> String {
        String(localized: .regionPickerRemoveSelection(region.localizedName))
    }

    static func regionCustomizeSubtitle(region: String) -> String {
        String(localized: .regionCustomizeSubtitle(region))
    }

    static func regionCustomizeStep(current: Int, total: Int) -> String {
        String(localized: .regionCustomizeStep(current, total))
    }

    static func regionColorAccessibility(_ token: RegionColorToken) -> String {
        String(localized: .regionCustomizeColorAccessibility(token.rawValue))
    }

    // MARK: Accessibility (composed)

    static func regionDaysAccessibility(region: String, days: Int) -> String {
        WherePresenceFormat.regionDaysAccessibility(region: region, days: dayCount(days))
    }

    static func regionDaysEstimatedAccessibility(
        region: String,
        recordedDays: Int,
        estimatedDays: Int,
    ) -> String {
        String(localized: .commonRegionDaysEstimatedAccessibility(
            region,
            dayCount(recordedDays),
            dayCount(estimatedDays),
        ))
    }

    static func calendarMonthAccessibility(
        regionTotals: [RegionDayTally],
        regionCombinationTotals: [RegionCombinationDayTally],
        needsAttentionDays: Int,
        evidenceDays: Int,
        plannedRegionTotals: [RegionDayTally],
    ) -> String {
        var components = regionTotals.map {
            regionDaysAccessibility(region: $0.region.localizedName, days: $0.days)
        }
        if regionTotals.isEmpty {
            components.append(String(localized: .calendarMonthEmptyAccessibility))
        }
        components += regionCombinationTotals.map {
            String(localized: .calendarMonthCombinationAccessibility(
                dayCount($0.days),
                regionNamesAccessibility($0.regions),
            ))
        }
        if needsAttentionDays > 0 {
            components.append(String(localized: .calendarMonthNeedsAttentionAccessibility(
                needsAttentionDays,
            )))
        }
        if evidenceDays > 0 {
            components.append(String(localized: .calendarMonthEvidenceAccessibility(evidenceDays)))
        }
        components += plannedRegionTotals.map {
            String(localized: .calendarMonthPlannedAccessibility(
                dayCount($0.days),
                $0.region.localizedName,
            ))
        }
        return accessibilityList(components)
    }

    static func calendarMonthLabel(
        month: CalendarMonth,
        planningSummary: [PlanningRegionSummary],
        calendar: Calendar,
    ) -> String {
        var totals = [calendarMonthAccessibility(
            regionTotals: month.regionTotals,
            regionCombinationTotals: month.regionCombinationTotals,
            needsAttentionDays: 0,
            evidenceDays: 0,
            plannedRegionTotals: [],
        )]
        for summary in planningSummary {
            if summary.plannedDays.upper > 0 {
                let kind: LocalizedStringResource = summary.plannedDays.isExact
                    ? .planningCalendarPlanned : .planningCalendarPossible
                totals.append(WherePresenceFormat.regionDaysAccessibility(
                    region: String(localized: .planningCalendarMonthSummary(
                        summary.region.localizedName,
                        String(localized: kind),
                    )),
                    days: dayCount(summary.plannedDays),
                ))
            }
            if summary.homeDays.upper > 0 {
                totals.append(WherePresenceFormat.regionDaysAccessibility(
                    region: String(localized: .planningCalendarMonthSummary(
                        summary.region.localizedName,
                        String(localized: .planningCalendarHome),
                    )),
                    days: dayCount(summary.homeDays),
                ))
            }
        }
        return String(localized: .calendarMonthLabelAccessibility(
            calendarMonthAndYear(month.startOfMonth, calendar: calendar),
            totals.joined(separator: "; "),
        ))
    }

    static func calendarMonthAndYear(_ date: Date, calendar: Calendar) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
            .month(.wide).year()
        return date.formatted(format)
    }

    static func calendarInspectionDay(
        _ day: CalendarDay,
        calendar: Calendar,
        abbreviated: Bool = false,
    ) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
            .weekday(abbreviated ? .abbreviated : .wide)
            .month(abbreviated ? .abbreviated : .wide).day()
        return day.startOfDay(in: calendar).formatted(format)
    }

    static func calendarAttachmentAction(count: Int) -> String {
        String(localized: .calendarTooltipAttachments(count.formatted()))
    }

    static func calendarFlightTime(_ instant: Date, calendar: Calendar) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day().hour().minute()
        return instant.formatted(format)
    }

    static func calendarFlightPeriod(_ period: DateInterval, calendar: Calendar) -> String {
        let start = calendarFlightTime(period.start, calendar: calendar)
        guard period.start != period.end else { return start }
        let time = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).hour().minute()
        let end = calendar.isDate(period.start, inSameDayAs: period.end)
            ? period.end.formatted(time) : calendarFlightTime(period.end, calendar: calendar)
        return String(localized: .calendarTooltipPeriod(start, end))
    }

    static func calendarDateRange(
        _ dates: ClosedRange<CalendarDay>,
        calendar: Calendar,
    ) -> String {
        let format = Date.FormatStyle(
            date: .omitted,
            time: .omitted,
            calendar: calendar,
            timeZone: calendar.timeZone,
        ).month(.wide).day()
        let start = dates.lowerBound.startOfDay(in: calendar).formatted(format)
        guard dates.lowerBound != dates.upperBound else { return start }
        return String(localized: .calendarSpanDatesAccessibility(
            start,
            dates.upperBound.startOfDay(in: calendar).formatted(format),
        ))
    }

    static func calendarSpanAccessibility(
        dates: ClosedRange<CalendarDay>,
        details: [String],
        calendar: Calendar,
    ) -> String {
        String(localized: .calendarSpanAccessibility(
            calendarDateRange(dates, calendar: calendar),
            details.formatted(.list(type: .and)),
        ))
    }

    static func calendarBadgeAccessibility(badge: String, dates: String) -> String {
        String(localized: .calendarSpanBadgeAccessibility(badge, dates))
    }

    private static func regionNamesAccessibility(_ regions: [Region]) -> String {
        accessibilityList(regions.map(\.localizedName))
    }

    private static func accessibilityList(_ components: [String]) -> String {
        components.formatted(.list(type: .and))
    }

    static func calendarDayAccessibility(
        date: Date,
        regions: [Region],
        needsAttention: Bool,
        hasEvidence: Bool,
        isPlanned: Bool,
    ) -> String {
        var label = calendarDayBase(date: date, regions: regions, needsAttention: needsAttention)
        if isPlanned {
            label = String(localized: .calendarDayPlannedAccessibility(label))
        }
        guard hasEvidence else { return label }
        // Append the attachment cue so VoiceOver announces it after the day's
        // regions/status, e.g. "Monday, March 4, California, has evidence".
        return String(localized: .calendarDayHasEvidenceAccessibility(label))
    }

    private static func calendarDayBase(
        date: Date,
        regions: [Region],
        needsAttention: Bool,
    ) -> String {
        let day = date.formatted(.dateTime.weekday(.wide).month(.wide).day())
        if needsAttention {
            return String(localized: .calendarDayNeedsAttentionAccessibility(day))
        }
        if regions.isEmpty {
            return String(localized: .calendarDayEmptyAccessibility(day))
        }
        let names = regions.map(\.localizedName).joined(separator: ", ")
        return String(localized: .calendarDayAccessibility(day, names))
    }

    static func timelineRowAccessibility(region: String, range: String, days: Int) -> String {
        String(localized: .timelineRowAccessibility(region, range, dayCount(days)))
    }

    static func planningRowAccessibility(
        region: String,
        range: String,
        days: DayBounds,
        membership: PlanningDayPresence.Membership,
    ) -> String {
        String(localized: .timelinePlanningRowAccessibility(
            region,
            range,
            dayCount(days),
            planningMembership(membership),
        ))
    }

    static func timelinePlannedRowAccessibility(
        region: String,
        range: String,
        days: Int,
    ) -> String {
        String(localized: .timelinePlannedRowAccessibility(region, range, dayCount(days)))
    }

    static func evidenceCapture(
        _ date: Date,
        style: Date.FormatStyle.DateStyle,
        calendar: Calendar,
    ) -> String {
        date.formatted(Date.FormatStyle(
            date: style,
            time: .shortened,
            calendar: calendar,
            timeZone: calendar.timeZone,
        ))
    }

    static func evidenceRowValue(_ evidence: Evidence, calendar: Calendar) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).hour()
            .minute()
        let time = evidence.capturedAt.formatted(format)
        guard let note = evidence.note, !note.isEmpty else { return time }
        return accessibilityList([time, note])
    }

    static func evidenceRowAccessibility(
        kind: EvidenceKind,
        date: Date,
        calendar: Calendar,
    ) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
        let day = date.formatted(format.month(.wide).day().year())
        return String(localized: .evidenceRowAccessibility(kind.displayName, day))
    }

    // MARK: Resolution

    static func resolutionReviewDate(_ day: CalendarDay, calendar: Calendar) -> String {
        let format = Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day().year()
        return day.startOfDay(in: calendar).formatted(format)
    }

    static func resolutionSectionHeader(_ category: DataIssueCategory) -> String {
        switch category {
            case .missingDays: String(localized: .resolutionSectionMissingDays)
            case .borderDrift: String(localized: .resolutionSectionBorderDrift)
            case .abruptChange: String(localized: .resolutionSectionAbruptChange)
            case .flightDay: String(localized: .resolutionSectionFlightDay)
        }
    }

    static func resolutionCategoryList(_ categories: Set<DataIssueCategory>) -> String {
        DataIssueCategory.allCases
            .filter(categories.contains)
            .map(resolutionSectionHeader)
            .formatted(.list(type: .and))
    }

    static func driftRowSubtitle(region: String, distance: String) -> String {
        String(localized: .resolutionDriftSubtitle(region, distance))
    }

    static func resolutionAbruptRowTitle(earlier: Set<Region>, later: Set<Region>) -> String {
        let earlierNames = earlier.map(\.localizedName).sorted().joined(separator: ", ")
        let laterNames = later.map(\.localizedName).sorted().joined(separator: ", ")
        return String(localized: .resolutionAbruptRowTitle(earlierNames, laterNames))
    }

    static func resolutionFlightDetailExplanation(
        peakSpeedKMH: Double,
        removed: Set<Region>,
    ) -> String {
        let speed = Measurement(value: peakSpeedKMH, unit: UnitSpeed.kilometersPerHour)
            .formatted(.measurement(width: .abbreviated, usage: .general))
        let removedNames = removed.map(\.localizedName).sorted().joined(separator: ", ")
        return String(localized: .resolutionFlightDetailExplanation(speed, removedNames))
    }

    struct FlightStatusText {
        let title: LocalizedStringResource
        let explanation: LocalizedStringResource
    }

    static func flightStatus(
        _ review: GPSCorrectionReview,
        journey: FlightJourney?,
    ) -> FlightStatusText {
        if let journey {
            switch journey.progress {
                case .flightLikely:
                    return .init(
                        title: .flightStatusLikelyTitle,
                        explanation: .flightStatusLikelyDescription,
                    )
                case .awaitingArrival:
                    return .init(
                        title: .flightStatusWaitingTitle,
                        explanation: .flightStatusWaitingDescription,
                    )
                case let .completed(arrival):
                    if arrival.isTimingUncertain {
                        return .init(
                            title: .flightStatusUncertainTitle,
                            explanation: .flightStatusUncertainDescription,
                        )
                    }
                    if journey.members.count > 1 {
                        return .init(
                            title: .flightStatusArrivalTitle,
                            explanation: review.proposal == nil
                                ? .flightStatusSharedArrivalDescription :
                                .flightStatusReadyDescription,
                        )
                    }
            }
        }
        return switch review.state {
            case .pending:
                .init(
                    title: .flightStatusArrivalTitle,
                    explanation: .flightStatusArrivalDescription,
                )
            case .ready:
                .init(title: .flightStatusReadyTitle, explanation: .flightStatusReadyDescription)
            case .completed:
                .init(
                    title: .flightStatusCompletedTitle,
                    explanation: .flightStatusCompletedDescription,
                )
        }
    }

    static func flightRouteAccessibility(_ regions: GPSCorrectionReview.FlightRegions) -> String? {
        switch (regions.departure, regions.arrival) {
            case let (from?, to?):
                String(localized: .flightStatusRoute(from.localizedName, to.localizedName))
            case let (from?, nil):
                String(localized: .flightStatusRouteDeparture(from.localizedName))
            case let (nil, to?):
                String(localized: .flightStatusRouteArrival(to.localizedName))
            case (nil, nil): nil
        }
    }

    static func resolutionFlightApply(regions: Set<Region>) -> String {
        let names = regions.map(\.localizedName).sorted().joined(separator: ", ")
        return String(localized: .resolutionFlightApply(names))
    }

    static func relabelReasonBorderDrift(region: String, distance: String?) -> String {
        if let distance {
            return String(localized: .relabelReasonBorderDriftDistance(distance, region))
        }
        return String(localized: .relabelReasonBorderDrift(region))
    }

    static func relabelReasonFlight(removed: Set<Region>) -> String {
        let removedNames = removed.map(\.localizedName).sorted().joined(separator: ", ")
        return String(localized: .relabelReasonFlight(removedNames))
    }

    // MARK: Region map (developer)

    static func regionMapKind(_ kind: RegionGeometryPurpose) -> String {
        switch kind {
            case .tracking: String(localized: .regionMapKindTracking)
            case .display: String(localized: .regionMapKindDisplay)
        }
    }

    static func regionMapKindFooter(_ kind: RegionGeometryPurpose) -> String {
        switch kind {
            case .tracking: String(localized: .regionMapKindTrackingFooter)
            case .display: String(localized: .regionMapKindDisplayFooter)
        }
    }

    // MARK: About

    /// A build-metadata value, or a localized "Unknown" when the bundle doesn't
    /// carry one — so a blank row can never read as a real, empty value.
    static func aboutValue(_ value: String?) -> String {
        value ?? String(localized: .settingsAboutValueUnknown)
    }

    /// The commit the app was built from, flagged when the working tree had
    /// uncommitted changes so a developer build isn't mistaken for a
    /// reproducible one.
    static func aboutCommit(_ commit: BuildInfo.Commit?) -> String {
        guard let commit else { return String(localized: .settingsAboutValueUnknown) }
        return commit.isDirty
            ? String(localized: .settingsAboutCommitModified(commit.sha))
            : commit.sha
    }

    static func regionDataSourceRegionCount(_ count: Int) -> String {
        String(localized: .settingsAboutDataSourceRegionCount(count))
    }

    static func regionDataSourceFidelity(_ fidelity: RegionDataSource.Fidelity) -> String {
        switch fidelity {
            case .authoritative: String(localized: .settingsAboutDataSourceAuthoritative)
            case .community: String(localized: .settingsAboutDataSourceCommunity)
        }
    }

    static func regionDataSourceLicense(_ license: RegionDataSource.License) -> String {
        switch license {
            case let .publicDomain(rationale):
                String(localized: .settingsAboutDataSourcePublicDomain(rationale))
            case .openDatabase:
                String(localized: .settingsAboutDataSourceOpenDatabase)
            case .openGovernmentCanada:
                String(localized: .settingsAboutDataSourceOpenGovernmentCanada)
        }
    }

    static func regionDataSourcePublisher(_ url: URL) -> String {
        String(localized: .settingsAboutDataSourcePublisherLink(linkHost(url)))
    }

    static func regionDataSourceObtainedFrom(_ url: URL) -> String {
        String(localized: .settingsAboutDataSourceObtainedFromLink(linkHost(url)))
    }

    /// A link's bare host ("census.gov"), so a data-source link names where it
    /// goes instead of reading as an unlabeled "Publisher". Falls back to the
    /// whole URL for anything without a host.
    private static func linkHost(_ url: URL) -> String {
        guard let host = url.host() else { return url.absoluteString }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

extension WhereFormat {
    static func syncTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(
            date: .numeric,
            time: .standard,
            calendar: Calendar(identifier: .gregorian),
            timeZone: .autoupdatingCurrent,
        ))
    }

    static func syncFailure(_ date: Date, error: any Error) -> LocalizedStringResource {
        let reason: LocalizedStringResource = switch CloudSyncFailure(error) {
            case .network: .settingsSyncFailureNetwork
            case .storage: .settingsSyncFailureStorage
            case .account: .settingsSyncFailureAccount
            case .other: .settingsSyncFailureOther
        }
        return .settingsSyncActivityFailed(syncTime(date), String(localized: reason))
    }
}
