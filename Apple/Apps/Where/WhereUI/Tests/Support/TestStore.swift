import Foundation
import WhereCore

/// Thrown by `TestStore.setManualDay` when failure injection is enabled.
struct ManualSaveFailure: Error, Equatable {}

struct PrimaryRegionSaveFailure: Error, Equatable {}

struct SavedRegionCheckFailure: Error, Equatable {}

/// Thrown by planned-stay writes when failure injection is enabled.
struct PlannedStaySaveFailure: Error, Equatable {}

struct EvidenceReadFailure: Error, Equatable {}

/// Thrown by `TestStore.samples(in:)` when failure injection is enabled, so a
/// year-report load can be forced to fail.
struct SampleReadFailure: LocalizedError, Equatable {
    var errorDescription: String? {
        "The history store is unavailable."
    }
}

/// Thrown by the Devices settings save-failure hooks below.
struct RecordingDeviceSaveFailure: Error, Equatable {}

/// Test `WhereStore` that forwards to an in-memory `SwiftDataStore` but adds
/// hooks the view-model tests need:
///
/// - `enableFirstSamplesGate()` suspends the first `samples(in:)` call until
///   the test releases it, so two `refresh()`es can be forced to complete out
///   of order (the stale-year race).
/// - `gateNextProfileRead(with:)` suspends a profile read after
///   capturing its result, so a committed change can race an initial load.
/// - `failNextRecordingDeviceWrite()` makes one Devices save fail without
///   contaminating later retry assertions.
/// - `failManualDays()` makes `setManualDay` throw, so manual-entry error
///   handling is exercisable without a real persistence fault.
///
/// Everything else forwards to the backing store so reads stay deterministic.
actor TestStore: WhereStore {
    nonisolated let openingID = WhereStoreOpeningID()

    /// Holds one store read or write at its suspension boundary until the test releases it.
    actor OperationGate {
        private enum State {
            case waiting
            case suspended(CheckedContinuation<Void, Never>)
            case released
        }

        private var state: State = .waiting
        private var hasArrived = false
        private var arrival: CheckedContinuation<Void, Never>?

        func waitUntilReached() async {
            guard !hasArrived else { return }
            await withCheckedContinuation { arrival = $0 }
        }

        func suspend() async {
            precondition(!hasArrived, "An operation gate must only suspend one operation")
            hasArrived = true
            arrival?.resume()
            arrival = nil
            if case .released = state {
                return
            }
            await withCheckedContinuation { state = .suspended($0) }
        }

        func release() {
            if case let .suspended(continuation) = state {
                continuation.resume()
            }
            state = .released
        }
    }

    private let backing: SwiftDataStore

    private var gateFirstSamplesCall = false
    private var nextSamplesReadGate: OperationGate?
    private var firstSamplesSeen = false
    private(set) var sampleReadCount = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var arrival: CheckedContinuation<Void, Never>?

    private var nextProfileReadGate: OperationGate?
    private var nextEvidenceReadGate: OperationGate?
    private var nextBlobReadGate: OperationGate?
    private var shouldFailNextEvidenceRead = false
    private var shouldFailNextBlobRead = false
    private(set) var blobReadCount = 0
    private var nextRecordingDevicesReadGate: OperationGate?

    private var nextPlanningOperationGate: OperationGate?
    private var nextPlannedStayWriteGate: OperationGate?
    private var nextExportReadGate: OperationGate?
    private var nextPrimaryRegionsWriteGate: OperationGate?
    private(set) var plannedStayWriteCount = 0
    private(set) var primaryRegionWriteCount = 0
    private(set) var savedRegionCheckCount = 0

    private var shouldFailNextSavedRegionCheck = false
    private var shouldFailNextPrimaryRegionsWrite = false
    private var shouldLoseNextRegionAcknowledgement = false
    private var shouldFailManualDay = false
    private var shouldFailPlannedStay = false
    private var failingStayID: PlannedStay.ID?
    private var shouldFailPlanningRead = false
    private var shouldFailSamples = false
    private var shouldFailNextRecordingDeviceWrite = false

    init() throws {
        backing = try SwiftDataStore.inMemory()
    }

    // MARK: - Test controls

    func enableFirstSamplesGate() {
        gateFirstSamplesCall = true
    }

    func gateNextSamplesRead(with gate: OperationGate) {
        precondition(nextSamplesReadGate == nil)
        nextSamplesReadGate = gate
    }

    /// Suspends until the gated first `samples(in:)` call has arrived.
    func awaitFirstSamplesCall() async {
        guard !firstSamplesSeen else { return }
        await withCheckedContinuation { arrival = $0 }
    }

    func releaseFirstSamplesCall() {
        gate?.resume()
        gate = nil
    }

    func gateNextProfileRead(with gate: OperationGate) {
        precondition(nextProfileReadGate == nil)
        nextProfileReadGate = gate
    }

    func gateNextEvidenceRead(with gate: OperationGate) {
        precondition(nextEvidenceReadGate == nil)
        nextEvidenceReadGate = gate
    }

    func gateNextBlobRead(with gate: OperationGate) {
        precondition(nextBlobReadGate == nil)
        nextBlobReadGate = gate
    }

    func failNextEvidenceRead() {
        shouldFailNextEvidenceRead = true
    }

    func failNextBlobRead() {
        shouldFailNextBlobRead = true
    }

    func failNextRecordingDeviceWrite() {
        shouldFailNextRecordingDeviceWrite = true
    }

    func gateNextRecordingDevicesRead(with gate: OperationGate) {
        precondition(nextRecordingDevicesReadGate == nil)
        nextRecordingDevicesReadGate = gate
    }

    func failManualDays() {
        shouldFailManualDay = true
    }

    func failPlanningReads() {
        shouldFailPlanningRead = true
    }

    func allowPlanningReads() {
        shouldFailPlanningRead = false
    }

    func gateNextPlanningRead(with gate: OperationGate) {
        precondition(nextPlanningOperationGate == nil, "The next planning read already has a gate")
        nextPlanningOperationGate = gate
    }

    func gateNextExportRead(with gate: OperationGate) {
        precondition(nextExportReadGate == nil, "The next export read already has a gate")
        nextExportReadGate = gate
    }

    func failPlannedStays() {
        shouldFailPlannedStay = true
    }

    func failPlannedStayWrite(for id: PlannedStay.ID) {
        failingStayID = id
    }

    func gateNextPlannedStayWrite(with gate: OperationGate) {
        precondition(nextPlannedStayWriteGate == nil, "The next planning write already has a gate")
        nextPlannedStayWriteGate = gate
    }

    /// Makes `samples(in:)` throw, so a `refresh()`'s year-report load fails and
    /// the model's `.failed` load state is exercisable.
    func failSamples() {
        shouldFailSamples = true
    }

    // MARK: - WhereStore

    func perform<T: Sendable>(_ block: @Sendable () async throws -> T) async throws -> T {
        let writesBefore = primaryRegionWriteCount
        let result = try await backing.perform(block)
        if shouldLoseNextRegionAcknowledgement, primaryRegionWriteCount > writesBefore {
            // A failure thrown inside the transaction would roll the write back.
            shouldLoseNextRegionAcknowledgement = false
            throw PrimaryRegionSaveFailure()
        }
        return result
    }

    nonisolated func changes() -> AsyncStream<Void> {
        backing.changes()
    }

    func dataGeneration() async throws -> WhereDataGeneration {
        try await backing.dataGeneration()
    }

    func recordingDeviceResetBarrier(
        for registrationGenerationID: WhereDataGenerationID,
    ) async throws -> Date? {
        try await backing.recordingDeviceResetBarrier(for: registrationGenerationID)
    }

    func rotateDataGeneration(
        reason: WhereDataGenerationReason,
        changedBy deviceID: RecordingDeviceID,
        at date: Date,
    ) async throws -> WhereDataGeneration {
        try await backing.rotateDataGeneration(reason: reason, changedBy: deviceID, at: date)
    }

    func backupImportReceipt(
        id: UUID,
        installationID: RecordingDeviceID,
    ) async throws -> BackupImportReceipt? {
        try await backing.backupImportReceipt(id: id, installationID: installationID)
    }

    func addBackupImportReceipt(
        id: UUID,
        installationID: RecordingDeviceID,
    ) async throws {
        try await backing.addBackupImportReceipt(id: id, installationID: installationID)
    }

    func removeBackupImportReceipt(
        id: UUID,
        installationID: RecordingDeviceID,
    ) async throws {
        try await backing.removeBackupImportReceipt(id: id, installationID: installationID)
    }

    func add(sample: LocationSample) async throws {
        try await backing.add(sample: sample)
    }

    func samples(in interval: DateInterval) async throws -> [LocationSample] {
        sampleReadCount += 1
        let readGate = nextSamplesReadGate
        nextSamplesReadGate = nil
        await readGate?.suspend()
        if shouldFailSamples {
            throw SampleReadFailure()
        }
        if gateFirstSamplesCall, !firstSamplesSeen {
            firstSamplesSeen = true
            let samples = try await backing.samples(in: interval)
            arrival?.resume()
            arrival = nil
            await withCheckedContinuation { gate = $0 }
            return samples
        }
        return try await backing.samples(in: interval)
    }

    func allSamples() async throws -> [LocationSample] {
        let gate = nextExportReadGate
        nextExportReadGate = nil
        if let gate {
            await gate.suspend()
        }
        return try await backing.allSamples()
    }

    func sampleAttributionRevisions(for sampleIDs: Set<UUID>) async throws
        -> [SampleAttributionRevision]
    {
        try await backing.sampleAttributionRevisions(for: sampleIDs)
    }

    func allSampleAttributionRevisions() async throws -> [SampleAttributionRevision] {
        try await backing.allSampleAttributionRevisions()
    }

    func addSampleAttributionRevision(_ revision: SampleAttributionRevision) async throws {
        try await backing.addSampleAttributionRevision(revision)
    }

    func recordingDevices() async throws -> [RecordingDevice] {
        let gate = nextRecordingDevicesReadGate
        nextRecordingDevicesReadGate = nil
        await gate?.suspend()
        return try await backing.recordingDevices()
    }

    func recordingDeviceProfiles() async throws -> [RecordingDeviceProfile] {
        let profiles = try await backing.recordingDeviceProfiles()
        let gate = nextProfileReadGate
        nextProfileReadGate = nil
        await gate?.suspend()
        return profiles
    }

    func addRecordingDeviceProfile(_ profile: RecordingDeviceProfile) async throws {
        try await backing.addRecordingDeviceProfile(profile)
    }

    func setRecordingDeviceNickname(
        _ nickname: String?,
        for deviceID: RecordingDeviceID,
    ) async throws {
        if shouldFailNextRecordingDeviceWrite {
            shouldFailNextRecordingDeviceWrite = false
            throw RecordingDeviceSaveFailure()
        }
        try await backing.setRecordingDeviceNickname(nickname, for: deviceID)
    }

    func recordingDeviceCheckIns() async throws -> [RecordingDeviceCheckIn] {
        try await backing.recordingDeviceCheckIns()
    }

    func setRecordingDeviceCheckIn(_ checkIn: RecordingDeviceCheckIn) async throws {
        try await backing.setRecordingDeviceCheckIn(checkIn)
    }

    func recordingDeviceRemovals() async throws -> [RecordingDeviceRemoval] {
        try await backing.recordingDeviceRemovals()
    }

    func addRecordingDeviceRemoval(_ archive: RecordingDeviceRemoval) async throws {
        try await backing.addRecordingDeviceRemoval(archive)
    }

    func write(evidence: Evidence, blob: Data?) async throws {
        try await backing.write(evidence: evidence, blob: blob)
    }

    func evidence(in interval: DateInterval) async throws -> [Evidence] {
        let gate = nextEvidenceReadGate
        nextEvidenceReadGate = nil
        let fail = shouldFailNextEvidenceRead
        shouldFailNextEvidenceRead = false
        let records = try await backing.evidence(in: interval)
        await gate?.suspend()
        if fail {
            throw EvidenceReadFailure()
        }
        return records
    }

    func evidence(withID id: UUID) async throws -> Evidence? {
        try await backing.evidence(withID: id)
    }

    func allEvidence() async throws -> [Evidence] {
        try await backing.allEvidence()
    }

    func evidenceBlob(for id: UUID) async throws -> Data? {
        blobReadCount += 1
        let gate = nextBlobReadGate
        nextBlobReadGate = nil
        let fail = shouldFailNextBlobRead
        shouldFailNextBlobRead = false
        let bytes = try await backing.evidenceBlob(for: id)
        await gate?.suspend()
        if fail {
            throw EvidenceReadFailure()
        }
        return bytes
    }

    func failNextPrimaryRegionsWrite() {
        shouldFailNextPrimaryRegionsWrite = true
    }

    func loseNextRegionAcknowledgement() {
        shouldLoseNextRegionAcknowledgement = true
    }

    func failNextSavedRegionCheck() {
        shouldFailNextSavedRegionCheck = true
    }

    func hasSavedPrimaryRegions() async throws -> Bool {
        savedRegionCheckCount += 1
        if shouldFailNextSavedRegionCheck {
            shouldFailNextSavedRegionCheck = false
            throw SavedRegionCheckFailure()
        }
        return try await backing.hasSavedPrimaryRegions()
    }

    func gateNextPrimaryRegionsWrite(with gate: OperationGate) {
        precondition(nextPrimaryRegionsWriteGate == nil)
        nextPrimaryRegionsWriteGate = gate
    }

    func primaryRegions() async throws -> [PrimaryRegion] {
        try await backing.primaryRegions()
    }

    func setPrimaryRegions(_ regions: [PrimaryRegion]) async throws {
        primaryRegionWriteCount += 1
        if let gate = nextPrimaryRegionsWriteGate {
            nextPrimaryRegionsWriteGate = nil
            await gate.suspend()
        }
        if shouldFailNextPrimaryRegionsWrite {
            shouldFailNextPrimaryRegionsWrite = false
            throw PrimaryRegionSaveFailure()
        }
        try await backing.setPrimaryRegions(regions)
    }

    func setManualDay(_ day: DayPresence) async throws {
        if shouldFailManualDay {
            throw ManualSaveFailure()
        }
        try await backing.setManualDay(day)
    }

    func clearManualDay(_ day: CalendarDay) async throws {
        try await backing.clearManualDay(day)
    }

    func manualDays(in dayRange: ClosedRange<CalendarDay>) async throws -> [DayPresence] {
        try await backing.manualDays(in: dayRange)
    }

    func allManualDays() async throws -> [DayPresence] {
        try await backing.allManualDays()
    }

    func clear(
        in interval: DateInterval,
        manualDays dayRange: ClosedRange<CalendarDay>,
        changedBy deviceID: RecordingDeviceID,
    ) async throws {
        try await backing.clear(in: interval, manualDays: dayRange, changedBy: deviceID)
    }

    func dismissedIssueIDs() async throws -> Set<DataIssueID> {
        try await backing.dismissedIssueIDs()
    }

    func allDismissedIssues() async throws -> [DismissedIssue] {
        try await backing.allDismissedIssues()
    }

    func setIssueDismissed(
        _ dismissed: Bool,
        id: DataIssueID,
        by deviceID: RecordingDeviceID,
    ) async throws {
        try await backing.setIssueDismissed(dismissed, id: id, by: deviceID)
    }

    func restoreDismissedIssue(_ issue: DismissedIssue) async throws {
        try await backing.restoreDismissedIssue(issue)
    }

    func plannedStayRecords() async throws -> [PlannedStayRecord] {
        let gate = nextPlanningOperationGate
        nextPlanningOperationGate = nil
        let result: Result<[PlannedStayRecord], Error>
        do {
            if shouldFailPlanningRead {
                throw PlannedStaySaveFailure()
            }
            result = try await .success(backing.plannedStayRecords())
        } catch {
            result = .failure(error)
        }
        if let gate {
            await gate.suspend()
        }
        return try result.get()
    }

    func homeRegionRecords() async throws -> [HomeRegionRecord] {
        try await backing.homeRegionRecords()
    }

    func replaceHomeRegionRecord(with record: HomeRegionRecord) async throws {
        if shouldFailPlannedStay {
            throw PlannedStaySaveFailure()
        }
        try await backing.replaceHomeRegionRecord(with: record)
    }

    func restoreHomeRegionRecord(_ record: HomeRegionRecord) async throws {
        try await backing.restoreHomeRegionRecord(record)
    }

    func replacePlannedStayRecord(with record: PlannedStayRecord) async throws {
        plannedStayWriteCount += 1
        let gate = nextPlannedStayWriteGate
        nextPlannedStayWriteGate = nil
        if let gate {
            await gate.suspend()
        }
        if shouldFailPlannedStay || record.stayID == failingStayID {
            throw PlannedStaySaveFailure()
        }
        try await backing.replacePlannedStayRecord(with: record)
    }

    func restorePlannedStayRecord(_ record: PlannedStayRecord) async throws {
        try await backing.restorePlannedStayRecord(record)
    }
}
