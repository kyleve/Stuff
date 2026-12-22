import Foundation
import RegionKit

/// Persists independent travel plans and the home region used for unplanned days.
/// Each plan and the home choice resolve synced revisions through their own register.
public struct PlannedStayCoordinator: Sendable {
    public enum PlanningError: Error, Equatable, LocalizedError {
        case stayNotFound
        case stayAlreadyExists
        case stayChanged

        public var errorDescription: String? {
            switch self {
                case .stayNotFound:
                    String(localized: .planningErrorStayNotFound)
                case .stayAlreadyExists:
                    String(localized: .planningErrorStayAlreadyExists)
                case .stayChanged:
                    String(localized: .planningErrorStayChanged)
            }
        }
    }

    private let store: any WhereStore
    private let currentDeviceID: RecordingDeviceID
    private let now: @Sendable () -> Date

    init(
        store: any WhereStore,
        currentDeviceID: RecordingDeviceID,
        now: @escaping @Sendable () -> Date,
    ) {
        self.store = store
        self.currentDeviceID = currentDeviceID
        self.now = now
    }

    /// Read completed and upcoming plans with the home choice from one store snapshot.
    /// Reading never expires intent or changes recorded history.
    public func snapshot() async throws -> PlanningSnapshot {
        try await store.readSnapshot {
            let winners = try await latestRecords()
            let home = try await latestHomeRecord()
            let stays = winners.values.compactMap(\.value).sorted { lhs, rhs in
                if lhs.arrival.earliest != rhs.arrival.earliest {
                    return lhs.arrival.earliest < rhs.arrival.earliest
                }
                return lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString
            }
            return PlanningSnapshot(stays: stays, homeRegion: home?.region)
        }
    }

    /// Persist a new draft with its stable identity. An identical retry is a no-op.
    public func create(_ stay: PlannedStay) async throws {
        try stay.validate()
        try await store.performInCurrentGeneration {
            if let latest = try await latestRecords()[stay.id] {
                guard latest.value == stay else { throw PlanningError.stayAlreadyExists }
                return
            }
            try await write(stayID: stay.id, value: stay, after: nil)
        }
    }

    /// A newly synced neighbor must not be moved without having appeared in the preview.
    public func update(_ edit: PlannedStayEdit) async throws {
        try edit.updated.validate()
        try await store.performInCurrentGeneration {
            let records = try await latestRecords()
            guard let current = records[edit.updated.id]?.value else {
                throw PlanningError.stayNotFound
            }
            let confirmed = try PlannedStayEdit(
                replacing: current,
                with: edit.updated,
                in: records.values.compactMap(\.value),
            )
            guard edit.matches(confirmed) else { throw PlanningError.stayChanged }
            for stay in edit.changes {
                try await write(stayID: stay.id, value: stay, after: records[stay.id]?.updatedAt)
            }
        }
    }

    /// Keep a tombstone for this identity so delayed revisions cannot restore the deleted plan.
    public func delete(stayID: PlannedStay.ID) async throws {
        try await store.performInCurrentGeneration {
            let latest = try await latestRecords()[stayID]
            try await write(stayID: stayID, value: nil, after: latest?.updatedAt)
        }
    }

    /// A nil home choice selects historical estimates for unplanned days.
    public func setHomeRegion(_ region: Region?) async throws {
        try await store.performInCurrentGeneration {
            let latest = try await latestHomeRecord()
            let record = try HomeRegionRecord(
                id: UUID(),
                region: region,
                updatedAt: nextTimestamp(after: latest?.updatedAt),
                changedByDeviceID: currentDeviceID,
            )
            try await store.replaceHomeRegionRecord(with: record)
        }
    }

    private func latestRecords() async throws -> [PlannedStay.ID: PlannedStayRecord] {
        try await store.readSnapshot {
            let records = try await store.plannedStayRecords()
            return Dictionary(records.map { ($0.stayID, $0) }) { lhs, rhs in
                PlannedStayRecord.newer(lhs, than: rhs) ? lhs : rhs
            }
        }
    }

    private func latestHomeRecord() async throws -> HomeRegionRecord? {
        try await store.readSnapshot {
            try await store.homeRegionRecords().max { HomeRegionRecord.newer($1, than: $0) }
        }
    }

    private func write(
        stayID: PlannedStay.ID,
        value: PlannedStay?,
        after previous: Date?,
    ) async throws {
        let record = try PlannedStayRecord(
            id: UUID(),
            stayID: stayID,
            value: value,
            updatedAt: nextTimestamp(after: previous),
            changedByDeviceID: currentDeviceID,
        )
        try await store.replacePlannedStayRecord(with: record)
    }

    private func nextTimestamp(after previous: Date?) -> Date {
        let current = now()
        return previous.map { max(current, $0.addingTimeInterval(0.001)) } ?? current
    }
}
