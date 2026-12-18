@_spi(Testing) import WhereCore

/// Scope composition selects whether events describe the real installation or a demo world.
@MainActor
protocol ScopeCompatibilityEvents {
    var permitsVersionPublication: Bool { get }
    var syncsWithICloud: Bool { get }
    var isAdmitted: Bool { get }
    func requireAccess() throws
    func changes() -> AsyncStream<Void>
    func deviceRemoved(_ deviceID: RecordingDeviceID)
}

struct InstallationCompatibilityEvents: ScopeCompatibilityEvents {
    let services: WhereServices
    let coordinator: DataCompatibilityCoordinator
    let admission: DataCompatibilityAdmission
    var syncsWithICloud: Bool {
        #if DEBUG
            // Keeping the original cloud identity in an isolated test never enables transfers.
            if coordinator.usesLocalInspection {
                return false
            }
        #endif
        return admission.domain.usesCloudKit
    }

    var isAdmitted: Bool {
        #if DEBUG
            if coordinator.usesLocalInspection, !coordinator.isLocalAccessActive {
                return false
            }
        #endif
        return coordinator.state.admission == admission
    }

    func requireAccess() throws {
        try coordinator.requireAccess(admission)
    }

    #if DEBUG
        var permitsVersionPublication: Bool {
            !coordinator.usesLocalInspection
        }
    #else
        let permitsVersionPublication = true
    #endif

    func changes() -> AsyncStream<Void> {
        services.remoteDataChangeUpdates()
    }

    func deviceRemoved(_ deviceID: RecordingDeviceID) {
        coordinator.recordRemoval(of: deviceID)
    }
}

struct NoopScopeCompatibilityEvents: ScopeCompatibilityEvents {
    let permitsVersionPublication = false
    let syncsWithICloud = false
    let isAdmitted = true
    func requireAccess() throws {}
    func changes() -> AsyncStream<Void> {
        AsyncStream { $0.finish() }
    }

    func deviceRemoved(_: RecordingDeviceID) {}
}
