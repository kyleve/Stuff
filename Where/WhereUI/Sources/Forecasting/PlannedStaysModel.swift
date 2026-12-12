import BroadwayCore
import Foundation
import Observation
import RegionKit
import WhereCore

/// Planner presentation state over the report's shared planning snapshot.
@MainActor
@Observable
final class PlannedStaysModel {
    enum SaveState {
        case idle
        case saving
        case failed(Error)
    }

    struct EditorRoute: Identifiable {
        let id: PresentationID<EditorRoute>
        let mode: PlannedStayEditorModel.Mode
    }

    let report: YearReportModel
    private let initialRegion: Region?
    private(set) var addStart: PlannedStayStart
    private(set) var pendingAddID: PresentationID<EditorRoute>?
    var editorRoute: EditorRoute?
    var showsPast = false
    private(set) var saveState: SaveState = .idle

    init(report: YearReportModel, initialRegion: Region?) {
        self.report = report
        self.initialRegion = initialRegion
        addStart = report.preferences.plannedStayStart
    }

    var upcoming: [PlannedStay] {
        sortedStays.filter { $0.departure.latest >= report.forecasts.today }
    }

    var past: [PlannedStay] {
        Array(sortedStays.filter { $0.departure.latest < report.forecasts.today }.reversed())
    }

    var overlaps: [PlannedStayOverlap] {
        report.forecasts.planning.overlaps(asOf: report.forecasts.today)
    }

    var isSaving: Bool {
        if case .saving = saveState {
            return true
        }
        return false
    }

    private var sortedStays: [PlannedStay] {
        report.forecasts.planning.stays.sorted {
            if $0.arrival.earliest != $1.arrival.earliest {
                return $0.arrival.earliest < $1.arrival.earliest
            }
            return $0.id.rawValue.uuidString < $1.id.rawValue.uuidString
        }
    }

    func add() {
        add(starting: addStart)
    }

    func add(starting start: PlannedStayStart) {
        if start != addStart {
            addStart = start
            report.preferences.plannedStayStart = start
        }
        switch start {
            case .today:
                pendingAddID = nil
                editorRoute = EditorRoute(
                    id: PresentationID(),
                    mode: .new(initialRegion: initialRegion),
                )
            case .endOfLastStay:
                pendingAddID = PresentationID()
        }
    }

    func loadRequestedStart() async {
        guard let id = pendingAddID else { return }
        // The scene can still be refreshing its year report after the previous
        // save. Read the committed itinerary before seeding this draft.
        let planning = await report.forecasts.refreshedPlanning()
        guard !Task.isCancelled, id == pendingAddID else { return }
        pendingAddID = nil
        guard let planning else { return }
        editorRoute = EditorRoute(
            id: id,
            mode: .new(initialRegion: initialRegion, start: planning.lastDeparture),
        )
    }

    func edit(_ stay: PlannedStay) {
        pendingAddID = nil
        editorRoute = EditorRoute(id: PresentationID(), mode: .edit(stay))
    }

    func usesDefiniteOverlap(_ stay: PlannedStay) -> Bool {
        overlaps.contains {
            ($0.firstStayID == stay.id || $0.secondStayID == stay.id) && $0.certainRange != nil
        }
    }

    func usesPossibleOverlap(_ stay: PlannedStay) -> Bool {
        overlaps.contains {
            ($0.firstStayID == stay.id || $0.secondStayID == stay.id) && $0.certainRange == nil
        }
    }

    func usePastTravelPattern() async {
        guard !isSaving, report.forecasts.planning.homeRegion != nil else { return }
        saveState = .saving
        do {
            try await report.forecasts.setHomeRegion(nil)
            saveState = .idle
        } catch {
            saveState = .failed(error)
        }
    }

    func load() async {
        if !report.forecasts.hasLoaded {
            await report.forecasts.refresh()
        }
    }
}
