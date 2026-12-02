import Foundation

/// Failures while storing recording devices and their policies.
public enum RecordingPersistenceError: Error, LocalizedError, Sendable, Hashable {
    case invalidHardwareModelIdentifier
    case incompleteRemovalHistory
    case conflictingImmutableRecord(id: UUID)
    case deviceNotFound(RecordingDeviceID)
    case currentDeviceNotRegistered(RecordingDeviceID)
    case currentDeviceRemoved(RecordingDeviceID)
    case revisionExhausted(RecordingDeviceID)
    case incompleteDataGenerationHistory
    case dataGenerationRevisionExhausted
    case dataGenerationChanged
    case recordingRewriteInProgress

    public var errorDescription: String? {
        switch self {
            case .invalidHardwareModelIdentifier:
                String(localized: .recordingErrorCorruptPolicyHistory)
            case .incompleteRemovalHistory:
                String(localized: .recordingErrorIncompletePolicyHistory)
            case .conflictingImmutableRecord:
                String(localized: .recordingErrorConflictingImmutableRecord)
            case .deviceNotFound:
                String(localized: .recordingErrorDeviceNotFound)
            case .currentDeviceNotRegistered:
                String(localized: .recordingErrorCurrentDeviceNotRegistered)
            case .currentDeviceRemoved:
                String(localized: .recordingErrorCurrentDevicePolicyUnknown)
            case .revisionExhausted:
                String(localized: .recordingErrorRevisionExhausted)
            case .incompleteDataGenerationHistory:
                String(localized: .recordingErrorIncompleteDataGenerationHistory)
            case .dataGenerationRevisionExhausted:
                String(localized: .recordingErrorDataGenerationRevisionExhausted)
            case .dataGenerationChanged:
                String(localized: .recordingErrorDataGenerationChanged)
            case .recordingRewriteInProgress:
                String(localized: .recordingErrorRewriteInProgress)
        }
    }
}
