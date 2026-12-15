import BroadwayCore
import Foundation
import Observation
import WhereCore

/// View-scoped Devices settings state. Refreshes are read-only; commands originate only from
/// explicit row intents, so a CloudKit update can never submit a local recording choice.
@MainActor
@Observable
final class DevicesSettingsModel {
    struct Failure: Identifiable, Equatable {
        enum Context: Equatable {
            case initialLoad
            case operation(deviceID: RecordingDeviceID)
            case refresh
        }

        let id = PresentationID<Failure>()
        let context: Context
        let message: String
    }

    enum LoadState {
        case idle
        case loading
        case empty
        case loaded
        case failed(Failure)

        var isReadyForSearchFocus: Bool {
            switch self {
                case .loaded: true
                case .idle, .loading, .empty, .failed: false
            }
        }
    }

    private let session: WhereSession
    private(set) var state: LoadState = .idle
    private(set) var rows: [DeviceSettingsRowModel] = []
    private(set) var presentedFailure: Failure?
    @ObservationIgnored private var operationDeviceIDs: Set<RecordingDeviceID> = []

    var isShowingError: Bool {
        get { presentedFailure != nil }
        set {
            if !newValue {
                presentedFailure = nil
            }
        }
    }

    var presentedFailureCanRetry: Bool {
        switch presentedFailure?.context {
            case .refresh: true
            case .initialLoad, .operation, nil: false
        }
    }

    init(session: WhereSession) {
        self.session = session
    }

    #if DEBUG
        init(
            session: WhereSession,
            configurations: [RecordingDeviceConfiguration],
        ) {
            self.session = session
            apply(configurations)
            state = configurations.isEmpty ? .empty : .loaded
        }
    #endif

    func run() async {
        let updates = session.services.dataChangeUpdates()
        await load(showLoading: true)
        for await _ in updates {
            await load(showLoading: false)
        }
    }

    func retry() async {
        await load(showLoading: true)
    }

    subscript(recordingEnabledFor deviceID: RecordingDeviceID) -> Bool {
        get { rows.first { $0.id == deviceID }?.isEnabled ?? false }
        set {
            // The user can leave Devices before SwiftUI renders the changed toggle.
            // Submit the choice as part of the edit so it survives that dismissal.
            guard let row = rows.first(where: { $0.id == deviceID }),
                  row.requestRecordingChange(newValue) else { return }
            if !operationDeviceIDs.contains(deviceID) {
                Task { await processPendingOperations(for: row) }
            }
        }
    }

    func saveNickname(_ row: DeviceSettingsRowModel) async {
        row.requestNicknameSave()
        await processPendingOperations(for: row)
    }

    func remove(_ row: DeviceSettingsRowModel) async {
        row.requestRemoval()
        await processPendingOperations(for: row)
    }

    func requestPermission() async {
        await session.requestPermission()
        await load(showLoading: false)
    }

    private func load(showLoading: Bool) async {
        if showLoading, rows.isEmpty {
            state = .loading
        }
        do {
            try await apply(session.recordingDevices())
            state = rows.isEmpty ? .empty : .loaded
            switch presentedFailure?.context {
                case .refresh: presentedFailure = nil
                case .initialLoad, .operation, nil: break
            }
        } catch {
            let failure = Failure(
                context: rows.isEmpty ? .initialLoad : .refresh,
                message: error.localizedDescription,
            )
            if rows.isEmpty {
                state = .failed(failure)
            } else {
                presentedFailure = failure
            }
        }
    }

    private func processPendingOperations(for row: DeviceSettingsRowModel) async {
        guard operationDeviceIDs.insert(row.id).inserted else { return }
        defer { operationDeviceIDs.remove(row.id) }
        while let operation = row.beginNextOperation() {
            do {
                switch operation {
                    case let .setRecordingEnabled(enabled):
                        try await session.setRecordingEnabled(enabled)
                    case let .rename(nickname):
                        try await session.renameRecordingDevice(row.id, to: nickname)
                    case .remove:
                        try await session.removeRecordingDevice(row.id)
                }
                row.finish(operation)
                await load(showLoading: false)
                if operation == .remove {
                    return
                }
            } catch {
                let failure = row.fail(operation, error: error)
                presentedFailure = Failure(
                    context: .operation(deviceID: row.id),
                    message: failure.message,
                )
                // The controls are editable again while this read suspends. Keep draining
                // new edits because this loop still owns the device until it returns.
                await load(showLoading: false)
            }
        }
    }

    private func apply(_ configurations: [RecordingDeviceConfiguration]) {
        let existing = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
        rows = configurations.map { configuration in
            if let row = existing[configuration.id] {
                row.update(from: configuration)
                return row
            }
            return DeviceSettingsRowModel(configuration: configuration)
        }
    }
}
