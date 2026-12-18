import Foundation
import Observation
import RegionKit
import WhereCore

/// A stay draft. Calendar-day boundaries survive device timezone
/// changes; only the date-picker projections use the report's calendar.
@MainActor
@Observable
final class PlannedStayEditorModel {
    enum Mode {
        case new(initialRegion: Region?, start: CalendarDay? = nil)
        case edit(PlannedStay)
    }

    enum DraftError: Error {
        case missingRegion
        case invalidStay(Error)
    }

    enum Proposal {
        case new(PlannedStay)
        case edit(PlannedStayEdit)

        var stay: PlannedStay {
            switch self {
                case let .new(stay): stay
                case let .edit(edit): edit.updated
            }
        }

        var edit: PlannedStayEdit? {
            switch self {
                case .new: nil
                case let .edit(edit): edit
            }
        }
    }

    enum SaveState {
        case idle
        case saving
        case failed(Error)
    }

    struct Boundary: Equatable {
        enum Selection: Equatable {
            case exact(Date)
            case flexible(earliest: Date, latest: Date)
        }

        private var selection: Selection

        init(date: Date) {
            selection = .exact(date)
        }

        init(window: PlannedStay.DateWindow, calendar: Calendar) {
            let earliest = window.earliest.startOfDay(in: calendar)
            if window.isExact {
                selection = .exact(earliest)
            } else {
                selection = .flexible(
                    earliest: earliest,
                    latest: window.latest.startOfDay(in: calendar),
                )
            }
        }

        var isFlexible: Bool {
            get {
                switch selection {
                    case .exact: false
                    case .flexible: true
                }
            }
            set {
                guard newValue != isFlexible else { return }
                selection = newValue
                    ? .flexible(earliest: earliest, latest: earliest)
                    : .exact(earliest)
            }
        }

        var earliest: Date {
            get {
                switch selection {
                    case let .exact(date): date
                    case let .flexible(earliest, _): earliest
                }
            }
            set {
                switch selection {
                    case .exact:
                        selection = .exact(newValue)
                    case let .flexible(_, latest):
                        selection = .flexible(earliest: newValue, latest: max(newValue, latest))
                }
            }
        }

        var latest: Date {
            get {
                switch selection {
                    case let .exact(date): date
                    case let .flexible(_, latest): latest
                }
            }
            set {
                switch selection {
                    case .exact:
                        selection = .exact(newValue)
                    case let .flexible(earliest, _):
                        selection = .flexible(earliest: min(earliest, newValue), latest: newValue)
                }
            }
        }

        func window(in calendar: Calendar) throws -> PlannedStay.DateWindow {
            try PlannedStay.DateWindow(
                earliest: CalendarDay(from: earliest, in: calendar),
                latest: CalendarDay(from: latest, in: calendar),
            )
        }
    }

    let report: YearReportModel
    nonisolated let stayID: PlannedStay.ID
    let regionSelection: PlanningRegionSelectionModel
    let mode: Mode
    var region: Region? {
        didSet {
            guard oldValue != region else { return }
            clearFeedback()
        }
    }

    var arrival: Boundary
    private var chosenDeparture: Boundary?
    var movesPrevious = true
    var movesNext = true

    /// Until the first explicit edit, a new stay can end as soon as its
    /// latest possible arrival. Moving the arrival keeps that default valid.
    var departure: Boundary {
        get { chosenDeparture ?? Boundary(date: arrival.latest) }
        set {
            guard newValue != departure else { return }
            chosenDeparture = newValue
        }
    }

    private(set) var saveState: SaveState = .idle
    private var lastEdit: Feedback?

    init(report: YearReportModel, mode: Mode) {
        self.report = report
        regionSelection = PlanningRegionSelectionModel(report: report, purpose: .destination)
        self.mode = mode
        switch mode {
            case let .edit(stay):
                stayID = stay.id
                region = stay.region
                arrival = Boundary(window: stay.arrival, calendar: report.calendar)
                chosenDeparture = Boundary(window: stay.departure, calendar: report.calendar)
            case let .new(initialRegion, start):
                stayID = PlannedStay.ID(rawValue: UUID())
                region = initialRegion
                let day = start ?? report.forecasts.today
                let date = day.startOfDay(in: report.calendar)
                arrival = Boundary(date: date)
        }
    }

    var isSaving: Bool {
        switch saveState {
            case .saving: true
            case .idle, .failed: false
        }
    }

    var isEditing: Bool {
        switch mode {
            case .new: false
            case .edit: true
        }
    }

    var validationMessage: String? {
        switch draft {
            case .success: nil
            case .failure(.missingRegion): String(localized: .plannedStayEditorDestinationRequired)
            case .failure(.invalidStay): String(localized: .plannedStayEditorInvalidDates)
        }
    }

    var canSave: Bool {
        guard !isSaving, case .success = draft else { return false }
        return true
    }

    var draft: Result<PlannedStay, DraftError> {
        proposal.map(\.stay)
    }

    var preview: Proposal? {
        guard case let .success(value) = proposal else { return nil }
        return value
    }

    private struct Dates {
        let arrival: PlannedStay.DateWindow
        let departure: PlannedStay.DateWindow
    }

    private var dates: Result<Dates, Error> {
        Result {
            try Dates(
                arrival: arrival.window(in: report.calendar),
                departure: departure.window(in: report.calendar),
            )
        }
    }

    var duration: DayBounds? {
        guard case let .success(dates) = dates,
              dates.arrival.latest <= dates.departure.earliest else { return nil }
        return dates.arrival.dayCount(through: dates.departure)
    }

    private var proposal: Result<Proposal, DraftError> {
        guard let region else { return .failure(.missingRegion) }
        do {
            let dates = try dates.get()
            let stay = try PlannedStay(
                id: stayID,
                region: region,
                arrival: dates.arrival,
                departure: dates.departure,
            )
            switch mode {
                case .new: return .success(.new(stay))
                case let .edit(original):
                    var edit = try PlannedStayEdit(
                        replacing: original,
                        with: stay,
                        in: report.forecasts.planning.stays,
                    )
                    edit.movesPrevious = movesPrevious
                    edit.movesNext = movesNext
                    return .success(.edit(edit))
            }
        } catch {
            return .failure(.invalidStay(error))
        }
    }

    var overlaps: [PlannedStayOverlap] {
        guard case let .success(proposal) = proposal else { return [] }
        let planning = report.forecasts.planning
        let snapshot = switch proposal {
            case let .new(stay):
                PlanningSnapshot(stays: planning.stays + [stay], homeRegion: planning.homeRegion)
            case let .edit(edit): edit.applying(to: planning)
        }
        return snapshot.overlaps(asOf: report.forecasts.today).forStay(stayID)
    }

    func load() async {
        if !report.forecasts.hasLoaded {
            await report.forecasts.refresh()
        }
        await regionSelection.load()
    }

    /// Submit the displayed proposal. A refresh between rendering and tapping
    /// Save must not silently substitute a different neighboring stay.
    func save(_ preview: Proposal?) async -> Bool {
        clearFeedback()
        guard !isSaving, let preview, preview.stay.id == stayID else { return false }
        saveState = .saving
        do {
            switch preview {
                case let .edit(edit): try await report.forecasts.update(edit)
                case let .new(stay): try await report.forecasts.create(stay: stay)
            }
            saveState = .idle
            return true
        } catch {
            saveState = .failed(error)
            return false
        }
    }

    func delete() async -> Bool {
        clearFeedback()
        guard isEditing, !isSaving else { return false }
        saveState = .saving
        do {
            try await report.forecasts.delete(stayID: stayID)
            saveState = .idle
            return true
        } catch {
            saveState = .failed(error)
            return false
        }
    }
}

extension PlannedStayEditorModel {
    enum Side: Hashable {
        case arrival
        case departure

        func linkedNeighbor(in edit: PlannedStayEdit) -> PlannedStay? {
            switch self {
                case .arrival: edit.movesPrevious ? edit.previous : nil
                case .departure: edit.movesNext ? edit.next : nil
            }
        }

        func day(in stay: PlannedStay) -> CalendarDay {
            switch self {
                case .arrival: stay.arrival.earliest
                case .departure: stay.departure.earliest
            }
        }
    }

    struct Feedback {
        struct Move {
            enum Direction {
                case earlier
                case later
            }

            let side: Side
            let neighbor: PlannedStay.ID
            let day: CalendarDay
            let direction: Direction
            let started = ContinuousClock.now
        }

        let countsDown: Bool?
        let move: Move?
        let started: ContinuousClock.Instant
        fileprivate let planning: PlanningSnapshot
    }

    /// Only user bindings pass through here. Seeding a draft or replacing the itinerary
    /// can change the proposal without anyone choosing a new date.
    subscript(boundary side: Side) -> Boundary {
        get {
            switch side {
                case .arrival: arrival
                case .departure: departure
            }
        }
        set {
            guard newValue != self[boundary: side] else { return }
            change(side) {
                switch side {
                    case .arrival: arrival = newValue
                    case .departure: departure = newValue
                }
            }
        }
    }

    subscript(movesNeighbor side: Side) -> Bool {
        get {
            switch side {
                case .arrival: movesPrevious
                case .departure: movesNext
            }
        }
        set {
            guard newValue != self[movesNeighbor: side] else { return }
            change(side) {
                switch side {
                    case .arrival: movesPrevious = newValue
                    case .departure: movesNext = newValue
                }
            }
        }
    }

    var feedback: Feedback? {
        guard let lastEdit, lastEdit.planning == report.forecasts.planning else { return nil }
        return lastEdit
    }

    func clearFeedback() {
        lastEdit = nil
    }

    func finishFeedback(_ edit: Feedback) {
        guard lastEdit?.started == edit.started else { return }
        clearFeedback()
    }

    private func change(_ side: Side, update: () -> Void) {
        let oldDuration = duration
        let oldEdit = preview?.edit
        update()

        let countsDown: Bool? = if let oldDuration, let duration, duration != oldDuration {
            (duration.lower, duration.upper) < (oldDuration.lower, oldDuration.upper)
        } else {
            nil
        }
        let move = linkedMove(on: side, after: oldEdit)
        guard countsDown != nil || move != nil else {
            clearFeedback()
            return
        }
        lastEdit = Feedback(
            countsDown: countsDown,
            move: move,
            started: move?.started ?? .now,
            planning: report.forecasts.planning,
        )
    }

    private func linkedMove(on side: Side, after oldEdit: PlannedStayEdit?) -> Feedback.Move? {
        guard case let .edit(original) = mode, let edit = preview?.edit,
              let neighbor = side.linkedNeighbor(in: edit) else { return nil }
        // Relinking moves the neighbor from its saved date. Repeated edits move it
        // from the last linked proposal, even when reversing towards the saved date.
        let before: CalendarDay = if let oldEdit,
                                     side.linkedNeighbor(in: oldEdit)?.id == neighbor.id
        {
            side.day(in: oldEdit.updated)
        } else {
            side.day(in: original)
        }
        let day = side.day(in: edit.updated)
        guard before != day else { return nil }
        return Feedback.Move(
            side: side,
            neighbor: neighbor.id,
            day: day,
            direction: day < before ? .earlier : .later,
        )
    }
}
