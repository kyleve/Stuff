import CloudKit

/// Reading account availability never looks up a user record or opens the compatibility zone.
public protocol CloudAccountStatusReading: Sendable {
    func accountStatus() async throws -> CloudAccountStatus
}

public enum CloudAccountStatus: Sendable, Equatable {
    case available
    case signedOut
    case restricted
    case temporarilyUnavailable
    case unknown

    init(_ status: CKAccountStatus) {
        switch status {
            case .available: self = .available
            case .noAccount: self = .signedOut
            case .restricted: self = .restricted
            case .temporarilyUnavailable: self = .temporarilyUnavailable
            case .couldNotDetermine: self = .unknown
            @unknown default: self = .unknown
        }
    }
}

/// The configured account is still worth checking when a signed-out launch opened local data.
/// Only the observer bound to the active store can supply transfer results.
public struct CloudSyncStatus: Sendable {
    public let account: any CloudAccountStatusReading
    private let observation: CloudKitImportReadiness?

    public init(account: any CloudAccountStatusReading, observation: CloudKitImportReadiness?) {
        self.account = account
        self.observation = observation
    }

    @MainActor public var activity: CloudSyncActivity? {
        observation?.activity
    }

    @MainActor func invalidate() {
        observation?.invalidate()
    }
}

/// Only expose explanations we can give without displaying CloudKit's raw error metadata.
public enum CloudSyncFailure {
    case network
    case storage
    case account
    case other

    public init(_ error: any Error) {
        switch (error as? CKError)?.code {
            case .networkFailure, .networkUnavailable: self = .network
            case .quotaExceeded: self = .storage
            case .notAuthenticated, .managedAccountRestricted: self = .account
            default: self = .other
        }
    }
}
