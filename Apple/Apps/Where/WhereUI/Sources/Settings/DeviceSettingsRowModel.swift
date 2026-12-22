import Foundation
import Observation
import SFSafeSymbols
import WhereCore

/// Editable presentation state for one synced recording device.
@MainActor
@Observable
final class DeviceSettingsRowModel: Identifiable {
    enum Operation: Equatable {
        case setRecordingEnabled(Bool)
        case rename(String)
        case remove
    }

    struct OperationFailure: Identifiable, Equatable {
        let id = UUID()
        let operation: Operation
        let message: String
    }

    enum OperationState: Equatable {
        case idle
        case saving(Operation)
        case failed(OperationFailure)
    }

    let id: RecordingDeviceID
    private(set) var modelName: String
    let kind: RecordingDeviceKind
    let isCurrent: Bool

    private var confirmedNickname: String
    private(set) var isEnabled: Bool
    private var pendingRecordingIntent = false
    private var wantsNicknameSave = false
    private var wantsRemoval = false

    var nickname: String
    private(set) var operationState: OperationState = .idle
    private(set) var status: RecordingDeviceStatus
    private(set) var lastSeenAt: Date

    init(configuration: RecordingDeviceConfiguration) {
        id = configuration.id
        modelName = configuration.device.modelName
        kind = configuration.device.kind
        isCurrent = configuration.isCurrentDevice
        let nickname = configuration.device.nickname ?? ""
        self.nickname = nickname
        confirmedNickname = nickname
        isEnabled = configuration.localAutomaticRecordingEnabled ?? false
        status = configuration.device.status
        lastSeenAt = configuration.device.lastSeenAt
    }

    func requestRecordingChange(_ enabled: Bool) -> Bool {
        guard isCurrent, isEnabled != enabled else { return false }
        isEnabled = enabled
        pendingRecordingIntent = true
        clearFailure(matching: .setRecordingEnabled(enabled))
        return true
    }

    var hasUnsavedNickname: Bool {
        normalizedNickname != (RecordingDeviceName.normalizedNickname(
            confirmedNickname,
            fallback: modelName,
        ) ?? "")
    }

    var canSaveNickname: Bool {
        hasUnsavedNickname && !isSaving
    }

    var isSaving: Bool {
        switch operationState {
            case .saving: true
            case .idle, .failed: false
        }
    }

    private var hasRecordingIntent: Bool {
        switch operationState {
            case .saving(.setRecordingEnabled): true
            case .idle, .saving(.rename), .saving(.remove), .failed: pendingRecordingIntent
        }
    }

    var displayName: String {
        RecordingDeviceName.displayName(nickname: nickname, fallback: modelName)
    }

    var systemSymbol: SFSymbol {
        kind.systemSymbol
    }

    func requestNicknameSave() {
        wantsNicknameSave = true
    }

    func requestRemoval() {
        precondition(!isCurrent, "The current device cannot remove itself.")
        wantsRemoval = true
    }

    func beginNextOperation() -> Operation? {
        guard !isSaving else { return nil }
        if wantsRemoval {
            wantsRemoval = false
            return begin(.remove)
        }
        if pendingRecordingIntent {
            pendingRecordingIntent = false
            return begin(.setRecordingEnabled(isEnabled))
        }
        if wantsNicknameSave, hasUnsavedNickname {
            wantsNicknameSave = false
            return begin(.rename(normalizedNickname))
        }
        wantsNicknameSave = false
        return nil
    }

    func finish(_ operation: Operation) {
        switch operation {
            case let .rename(nickname):
                confirmedNickname = nickname
            case .setRecordingEnabled, .remove:
                break
        }
        operationState = .idle
    }

    func fail(_ operation: Operation, error: any Error) -> OperationFailure {
        let failure = OperationFailure(operation: operation, message: error.localizedDescription)
        operationState = .failed(failure)
        return failure
    }

    func update(from configuration: RecordingDeviceConfiguration) {
        let newNickname = configuration.device.nickname ?? ""
        if !hasUnsavedNickname {
            nickname = newNickname
        }
        modelName = configuration.device.modelName
        confirmedNickname = newNickname
        // A refresh can still contain the old value while the local change is saving.
        if let enabled = configuration.localAutomaticRecordingEnabled, !hasRecordingIntent {
            isEnabled = enabled
        }
        status = configuration.device.status
        lastSeenAt = configuration.device.lastSeenAt
    }

    private var normalizedNickname: String {
        RecordingDeviceName.normalizedNickname(nickname, fallback: modelName) ?? ""
    }

    private func begin(_ operation: Operation) -> Operation {
        operationState = .saving(operation)
        return operation
    }

    private func clearFailure(matching operation: Operation) {
        guard case let .failed(failure) = operationState else { return }
        switch (failure.operation, operation) {
            case (.setRecordingEnabled, .setRecordingEnabled), (.rename, .rename):
                operationState = .idle
            case (.remove, _), (.setRecordingEnabled, _), (.rename, _):
                break
        }
    }
}

extension RecordingDeviceKind {
    var systemSymbol: SFSymbol {
        switch self {
            case .phone: .iphone
            case .tablet: .ipad
            case .computer: .desktopcomputer
            case .watch: .applewatch
            case .other: .appleLogo
        }
    }
}
