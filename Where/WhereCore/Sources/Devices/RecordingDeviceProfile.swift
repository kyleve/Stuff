import Foundation

/// Synced identity and display name for one installation.
public struct RecordingDeviceProfile: Identifiable, Codable, Sendable, Hashable {
    public let id: RecordingDeviceID
    public let systemName: String
    public let kind: RecordingDeviceKind
    public let registeredAt: Date
    public var hardwareModelIdentifier: String?
    public var nickname: String?
    /// Logical account generation in which this installation first registered. A profile is
    /// global and survives later rotations; this origin lets the target distinguish an
    /// interrupted first registration from an old installation entering a new generation.
    public let registrationGenerationID: WhereDataGenerationID

    public init(
        id: RecordingDeviceID,
        systemName: String,
        kind: RecordingDeviceKind,
        registeredAt: Date,
        registrationGenerationID: WhereDataGenerationID,
        hardwareModelIdentifier: String? = nil,
        nickname: String? = nil,
    ) {
        self.id = id
        self.systemName = systemName
        self.kind = kind
        // Canonicalize to the backup's Unix seconds so registration has the same identity
        // when created locally, read from an existing store, or restored from its JSON.
        self.registeredAt = Date(timeIntervalSince1970: registeredAt.timeIntervalSince1970)
        self.hardwareModelIdentifier = hardwareModelIdentifier
        self.nickname = nickname
        self.registrationGenerationID = registrationGenerationID
    }

    var hasValidHardwareModelIdentifier: Bool {
        hardwareModelIdentifier == RecordingDeviceName.nonblank(hardwareModelIdentifier)
    }

    public var modelName: String {
        RecordingDeviceName.modelName(for: hardwareModelIdentifier, systemName: systemName)
    }

    public var displayName: String {
        RecordingDeviceName.displayName(nickname: nickname, fallback: modelName)
    }

    func hasSameRegistration(as other: Self) -> Bool {
        id == other.id && systemName == other.systemName && kind == other.kind
            && registrationGenerationID == other.registrationGenerationID && registeredAt == other
            .registeredAt
    }

    /// Stable winner when CloudKit supplies conflicting immutable rows for one profile id.
    static func isCanonicalBefore(
        _ lhs: RecordingDeviceProfile,
        _ rhs: RecordingDeviceProfile,
    ) -> Bool {
        if lhs.registeredAt != rhs.registeredAt {
            return lhs.registeredAt < rhs.registeredAt
        }
        if lhs.systemName != rhs.systemName {
            return lhs.systemName < rhs.systemName
        }
        if lhs.kind.persistenceDiscriminator != rhs.kind.persistenceDiscriminator {
            return lhs.kind.persistenceDiscriminator < rhs.kind.persistenceDiscriminator
        }
        switch (lhs.kind.persistenceDetail, rhs.kind.persistenceDetail) {
            case (nil, .some): return true
            case (.some, nil): return false
            case let (.some(lhsDetail), .some(rhsDetail)) where lhsDetail != rhsDetail:
                return lhsDetail < rhsDetail
            case (.some, .some), (nil, nil): break
        }
        if lhs.registrationGenerationID != rhs.registrationGenerationID {
            return lhs.registrationGenerationID.rawValue.uuidString < rhs.registrationGenerationID
                .rawValue.uuidString
        }
        // Independently inserted copies can have the same installation ID. Prefer the copy
        // with known hardware and use its name as a stable tie-breaker until the rows converge.
        return (lhs.hardwareModelIdentifier ?? "", lhs.nickname ?? "") > (
            rhs.hardwareModelIdentifier ?? "",
            rhs.nickname ?? ""
        )
    }
}
