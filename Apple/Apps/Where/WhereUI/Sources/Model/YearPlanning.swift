import WhereCore

/// Your Year keeps the selected year's history and annual totals. Only dated plans
/// extend the current year's display, with Home filling gaps up to the last stay.
struct YearPlanning {
    let planning: PlanningSnapshot
    let today: CalendarDay
    let range: ClosedRange<CalendarDay>
    private let nextYearStays: [PlannedStayInterval]

    init(planning: PlanningSnapshot, year: Int, today: CalendarDay) {
        self.planning = planning
        self.today = today
        let selected = CalendarDay.yearRange(year)
        nextYearStays = year == today.year
            ? planning.stayIntervals(intersecting: year + 1, asOf: today) : []
        range = selected.lowerBound ... (nextYearStays.map(\.end).max() ?? selected.upperBound)
    }

    var additionalMonths: [CalendarDay] {
        guard !nextYearStays.isEmpty else { return [] }
        let end = range.upperBound
        let months = planning.homeRegion == nil
            ? Set(nextYearStays.flatMap { $0.start.month ... $0.end.month })
            : Set(1 ... end.month)
        return months.sorted().map { CalendarDay(year: end.year, month: $0, day: 1) }
    }

    func presence(on day: CalendarDay) -> PlanningDayPresence? {
        guard range.contains(day) else { return nil }
        return planning.plannedPresence(on: day, asOf: today)
    }

    func summaries(in month: CalendarMonth) -> [PlanningRegionSummary] {
        let start = month.firstCalendarDay
        guard range.contains(start), let last = month.days.last else { return [] }
        let end = CalendarDay(year: month.year, month: month.month, day: last.dayOfMonth)
        return planning.regionSummaries(in: start ... min(range.upperBound, end), asOf: today)
    }
}

extension YearReportModel {
    var yearPlanning: YearPlanning? {
        guard showsEstimatedTimeAndPlanning else { return nil }
        return YearPlanning(
            planning: forecasts.planning,
            year: selectedYear,
            today: forecasts.today,
        )
    }
}
