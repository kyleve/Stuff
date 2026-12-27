// WhereCore using CloudSyncKit · API proposal for review on #754
//
// Read these as excerpts inside WhereCore. No build target includes this file.
// The annotations are proposed macros. Where's existing value types, initializers
// and services stay in scope. Storage, revision metadata and transport stay private.
//
// See WhereDatabase.swift for model registration and opening the store.
// Compare a single destination save in PlannedStayCoordinator with TripEditor.
// Both use Editable<PlannedStay>. A form can also follow TripEditor as a sheet
// moves March 1–10 and 10–20 to March 1–12 and 12–20 before the outer save.
// PlannedStay stays immutable. Its revision information travels with the snapshot.

import CloudSyncKit
import Foundation
import RegionKit

// MARK: - The account tree

/// Where creates this tree once when proposing a new history. An ordinary fetch
/// of .primary in the accepted history never inserts missing data. Required children
/// derive their IDs from their owner and the stable relationship IDs in the model bundle.
@SyncedModel
struct Account {
    enum ID: String, Codable, Sendable { case primary }

    @Identity let id: ID
    @Owned(compatibility: .requiresVersion(1)) let plannedStays: Reference<PlannedStays>
    @Owned(compatibility: .requiresVersion(1)) let syncedSettings: Reference<SyncedSettings>
    @Owned(compatibility: .requiresVersion(1)) let devices: Reference<Devices>
    @Owned(compatibility: .requiresVersion(1)) let gpsRecording: Reference<GPSRecording>
    @Owned(compatibility: .requiresVersion(1)) let regions: Reference<Regions>
}

@SyncedModel
struct PlannedStays {
    /// Members is a typed collection reference. Adding a stay writes its own identity
    /// and membership. Removing the last stay leaves this owner in place.
    @Owned(compatibility: .requiresVersion(1)) let stays: Members<PlannedStay>

    func add(_ stay: PlannedStay) async throws {
        try await SyncContext.current.insert(stay, into: stays)
    }

    /// Register just the two membership checks needed to validate this action.
    /// Other trips can overlap or change independently.
    @Validation(
        for: MoveSharedDay.self,
        members: \.stays,
        participants: \.first,
        \.second,
        onFailure: .reject,
    )
    static func validateMove(
        _ first: Membership<PlannedStay>,
        _ second: Membership<PlannedStay>,
    ) throws {
        guard first.id != second.id, first.isMember, second.isMember else {
            throw MoveError.invalidParticipants
        }
    }
}

// MARK: - One stay

/// The default is one winning version per object. Here a new destination should
/// survive an offline extension of the same trip, so we opt into field merging.
/// Keep Where's ID, DateWindow and ValidationError. This sketch assumes typed
/// throws on the stay initializer and DateWindow.validate(). Version 1 is illustrative.
@SyncedModel(.mergeable, deletion: .deleteWins)
struct PlannedStay: Identifiable, Hashable, Codable, Sendable {
    @Identity let id: ID
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let region: Region
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let arrival: DateWindow
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let departure: DateWindow

    /// The existing throwing initializer and the archive reader call validate().
    /// Share these rules with the sync declarations after synthesized decoding.
    func validate() throws(ValidationError) {
        try Self.validateRegion(region)
        try Self.validateDates(Dates(arrival: arrival, departure: departure))
    }

    @Validation(\.region, onFailure: .reject)
    static func validateRegion(_ region: Region) throws(ValidationError) {
        guard region != .other, Region(rawValue: region.rawValue) != nil else {
            throw ValidationError.unsupportedRegion
        }
    }

    struct Dates {
        let arrival: DateWindow
        let departure: DateWindow
    }

    /// Each window is indivisible. Editing departure carries the arrival used to
    /// check it, with the original author's revision. It creates no arrival edit.
    @Validation(\.arrival, \.departure, onFailure: .reject)
    static func validateDates(_ dates: Dates) throws(ValidationError) {
        try dates.arrival.validate()
        try dates.departure.validate()
        guard dates.arrival.latest <= dates.departure.earliest else {
            throw ValidationError.arrivalAfterDeparture
        }
    }

    /// Combine independent winners if valid. Otherwise pick a complete authored pair.
    /// Editing the displayed dates settles known alternatives so they cannot surprise
    /// the traveler by resurfacing on a later extension.
    @ConflictGroup(\.arrival, \.departure, suppressedEdits: .acceptDisplayedOnEdit)
    static let dates: MergePolicy<Dates> = .mergeIfValid(otherwise: .latestEdit)
}

// MARK: - Two stays, one decision

enum MoveError: Error {
    case invalidParticipants
    case splitDay
}

/// The owner, participants and linked endpoints are explicit. A region change
/// in the same commit does not become part of the link.
@SyncAction(owner: \.plan)
@LinkedFields(\.first.departure, \.second.arrival)
struct MoveSharedDay: SyncAction {
    let plan: PlannedStays
    let second: PlannedStay
    let edit: PlannedStayEdit

    var first: PlannedStay {
        edit.original
    }

    /// Only the confirmed proposal supplies the new date. Capture the original
    /// neighbor as well. edit.next is already the proposed, changed value.
    fileprivate init(plan: PlannedStays, edit: PlannedStayEdit, among stays: [PlannedStay]) throws {
        guard edit.movesNext, let next = edit.next,
              let neighbor = stays.first(where: { $0.id == next.id })
        else { throw MoveError.invalidParticipants }
        self.plan = plan
        second = neighbor
        self.edit = edit
    }

    /// CloudSyncKit supplies a private child for this exact action. A direct
    /// call outside it must fail before changing either participant.
    func apply() async throws {
        let context = try SyncContext.current(for: self)
        let departure = edit.updated.departure
        try await context.edit(first) { $0.departure = departure }
        try await context.edit(second) { $0.arrival = departure }
    }

    /// Check the resulting endpoints. An import runs the rules without replaying
    /// apply(). Only a deliberate later edit based on the move can release the link.
    @Validation(
        \.first.departure,
        \.second.arrival,
        onFailure: .requestResolution(fallback: .reject),
    )
    static func validateLink(
        _ departure: PlannedStay.DateWindow,
        _ arrival: PlannedStay.DateWindow,
    ) throws {
        guard departure.isExact, departure == arrival else { throw MoveError.splitDay }
    }
}

// MARK: - WhereCore calls the API

extension PlannedStays {
    /// This proposal moves only the departure and the next stay's arrival.
    /// Rescheduling both ends and excluding a neighbor are different actions.
    func previewMove(
        for id: PlannedStay.ID,
        movingTo day: CalendarDay,
    ) async throws -> MoveSharedDay {
        let view = try SyncContext.current
        guard let first = try await view.fetch(stays.element(id: id)) else {
            throw PlannedStayCoordinator.PlanningError.stayNotFound
        }
        // Read the pre-edit view here. A fresh read after typing March 12 would
        // miss the March 10 neighbor. PlannedStayEdit checks for a unique match.
        let candidates = try await view.fetch(stays.filter(\.arrival, equalTo: first.departure))
        // Proposed value-copy helper. Preserve every other field on each stay.
        // PlannedStayEdit would use the same helper for the unique, exact neighbor.
        let updated = try first.changing { $0.departure = .init(exact: day) }
        let edit = try PlannedStayEdit(replacing: first, with: updated, in: candidates)
        return try MoveSharedDay(plan: self, edit: edit, among: candidates)
    }
}

/// A calendar follows the root. A preview follows its editor’s last valid view.
/// Keep edit() on the underlying context so a passive summary cannot open a writer.
struct PlanningReader {
    fileprivate let context: ReadContext

    func snapshot() async throws -> QueryResult<PlanningSnapshot> {
        try await context.read(Self.planningSnapshot)
    }

    /// Keep the previous plan marked pending until the editor has valid dates again.
    func observePlanning() -> Observation<PlanningSnapshot> {
        context.observe(Self.planningSnapshot)
    }

    private static func planningSnapshot(_ snapshot: ReadScope) throws -> PlanningSnapshot {
        let account = try snapshot.fetch(Account.self, id: .primary)
        let plan = try snapshot.fetch(account.plannedStays)
        let settings = try snapshot.fetch(account.syncedSettings)
        // Order inputs before constructing stays so the first invalid ID is stable.
        let ordered = plan.stays.sorted(by: \.arrival.earliest, then: \.id.rawValue.uuidString)
        let stays = try snapshot.fetch(ordered)
        return PlanningSnapshot(stays: stays, homeRegion: settings.forecastHome)
    }
}

/// WhereServices injects the admitted root. The owner of the Edit action keeps
/// the coordinator and gives the calendar only its planning reader.
struct PlannedStayCoordinator {
    private let root: RootContext

    init(root: RootContext) {
        self.root = root
    }

    var planning: PlanningReader {
        PlanningReader(context: root.reader)
    }

    /// Read when opening the destination picker. The picker shows stay.value.
    func stay(id: PlannedStay.ID) async throws -> Snapshot<PlannedStay> {
        let result = try await root.reader.read(Query(PlannedStay.self, id: id))
        return try result.requireCurrent()
    }

    /// A standalone edit starts from exactly what the traveler saw. Looking up
    /// the ID again here could silently accept another device's new destination.
    func changeDestination(
        of stay: Snapshot<PlannedStay>,
        to region: Region,
    ) async throws -> Snapshot<PlannedStay> {
        var trip = stay.editable()
        trip.region = region
        return try await root.save(trip)
    }

    @MainActor
    func editTrip(stayID: PlannedStay.ID) throws -> TripEditor {
        try TripEditor(stayID: stayID, editor: root.reader.edit())
    }
}

/// Where's editing flow retains this handle across prompts and failed saves.
/// The editor owns the live instance and staged work. Editable values are copies.
@MainActor
final class TripEditor {
    private let stayID: PlannedStay.ID
    private let editor: EditContext

    fileprivate init(stayID: PlannedStay.ID, editor: EditContext) {
        self.stayID = stayID
        self.editor = editor
    }

    var planning: PlanningReader {
        PlanningReader(context: editor.reader)
    }

    /// Copy pending input with its original revisions and proposals. With no
    /// pending input, start at the editor's latest accepted values and revisions.
    func editable() async throws -> Editable<PlannedStay> {
        try await editor.read(Query(PlannedStay.self, id: stayID).editable()).requireCurrent()
    }

    /// Compare the proposed region with the staged destination. An untouched
    /// date can be stale. A proposed date edit requires its own preview.
    func updateDestination(_ trip: Editable<PlannedStay>) throws {
        guard trip.id == stayID else { throw PlannedStayRecord.ValidationError.mismatchedStayID }
        try editor.update(trip, allowingOnly: \.region)
    }

    /// Every lookup of this stay in this context shares the same live instance.
    /// Open an independent form on a child context before binding its controls.
    func live() async throws -> PlannedStay.Live {
        try await editor.live(PlannedStay.self, id: stayID)
    }

    /// This one-shot move opens a clean child. A form uses SharedDaySheet with
    /// its retained child so a rejected confirmation preserves newer typing.
    /// For a stale accepted move, preview against the refreshed state just before
    /// that child. A successful sheet save replaces only that still-newest child.
    func moveSharedDay(
        to day: CalendarDay,
        replacing pending: Commit?,
        confirm: (PlannedStayEdit) async -> Bool,
    ) async throws -> Commit? {
        let sheet: EditContext = if let pending {
            try editor.edit(replacingLast: pending)
        } else {
            editor.edit()
        }
        defer { sheet.close() } // Discard only work that never reached the parent.
        let id = stayID
        let proposal = try await sheet.preview {
            let account = try await SyncContext.current.fetch(Account.self, id: .primary)
            let plan = try await SyncContext.current.fetch(account.plannedStays)
            return try await plan.previewMove(for: id, movingTo: day)
        }
        // No context binding during the prompt. The preview holds the action
        // and the evidence needed to recheck it at each enclosing save.
        guard await confirm(proposal.value.edit) else { return nil }
        try Task.checkCancellation()
        try await sheet.apply(proposal)
        return try await sheet.save()
    }

    /// Undo both dates together. A late Undo cannot remove a different child.
    func undo(_ move: Commit) async throws {
        try await editor.rollbackLast(expecting: move)
    }

    /// The first durable write. If a stale preview identifies the accepted move,
    /// offer to review it again. Saving the refreshed sheet still needs this call.
    func save() async throws {
        try await editor.save()
    }

    func cancel() {
        editor.close()
    }
}

// MARK: - Other branches and their different write policies

@SyncedModel
struct SyncedSettings {
    /// Clearing Home restores historical estimates. Home can be outside primary regions.
    @Synced(compatibility: .requiresVersion(1)) let forecastHome: Region?

    @Validation(\.forecastHome, onFailure: .reject)
    static func validateHome(_ home: Region?) throws(PlannedStay.ValidationError) {
        guard let home else { return }
        try PlannedStay.validateRegion(home)
    }
}

@SyncedModel
struct Devices {
    @Owned(compatibility: .requiresVersion(1)) let registered: Members<Device>
}

@SyncedModel
struct Device {
    @Identity let id: RecordingDeviceID
    @Synced(compatibility: .requiresVersion(1)) let nickname: String?
    @Owned(compatibility: .requiresVersion(1)) let settings: Reference<Settings>

    /// Another phone can rename this one. Only the matching installation can change
    /// its own preference. Where still checks registration, removal and OS permission.
    @SyncedModel(writer: .owningInstallation)
    struct Settings {
        /// nil means unconfirmed. The installation starts a fresh interval on return.
        @Synced(compatibility: .requiresVersion(1)) let automaticRecordingEnabled: Bool?
    }
}

@SyncedModel
struct GPSRecording {
    /// Same collection API as stays. Each ID admits a single immutable value.
    /// A retry with the same value is a no-op. A different value needs a new ID.
    @Owned(.appendOnly, compatibility: .requiresVersion(1))
    let samples: Members<LocationSample>

    @Owned(.appendOnly, compatibility: .requiresVersion(1))
    let corrections: Members<SampleAttributionRevision>

    struct RawInput {
        let samples: [LocationSample]
        let corrections: [SampleAttributionRevision]
    }

    /// Proposed indexed reads for LocationHistoryReader. A correction written today
    /// can change a sample from last year. Restrict by sample ID after the time query.
    func rawInput(in interval: DateInterval, from snapshot: ReadScope) throws -> RawInput {
        let observations = try snapshot.fetch(
            samples,
            where: \.timestamp,
            in: interval.start ..< interval.end,
        )
        let revisions = try snapshot.fetch(
            corrections,
            where: \.sampleID,
            in: Set(observations.map(\.id)),
        )
        return RawInput(samples: observations, corrections: revisions)
    }

    /// A correction may arrive before its sample. Its own ID identifies the edit.
    /// sampleID identifies the observation. nil restores GPS and an empty set excludes it.
    func record(_ correction: SampleAttributionRevision) async throws {
        try await SyncContext.current.insert(correction, into: corrections)
    }
}

@SyncedModel
struct Regions {
    /// Removing a primary link retains the region's settings and historical visits.
    /// Concurrent picks of France and Ontario survive. Two picks of Ontario give one link.
    @Owned(compatibility: .requiresVersion(1)) let settings: Members<RegionSettings>
    @Relationship(onDelete: .removeLink, compatibility: .requiresVersion(1))
    let primary: Members<RegionSettings>
}

@SyncedModel(.mergeable)
struct RegionSettings {
    @Identity let region: Region
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let order: Int
    @Owned(compatibility: .requiresVersion(1)) let appearance: Reference<Appearance>?

    /// An unstyled region uses Where's defaults. A saved appearance is complete.
    /// An offline color change can coexist with a new symbol from another phone.
    @SyncedModel(.mergeable)
    struct Appearance {
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let color: RegionColorToken
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let emoji: String
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let symbolName: RegionSymbol
    }
}

// MARK: - A confirmation inside a long-lived date sheet

/// WhereCore keeps the exact action and its revision checks in the sheet.
/// WhereUI gets immutable values for the prompt, including the neighbor before the move.
public struct MovePrompt: Identifiable, Sendable {
    public struct ID: Hashable, Sendable {
        fileprivate let rawValue: UUID
    }

    public let id: ID
    public let edit: PlannedStayEdit
    public let originalNeighbor: PlannedStay

    public var originalStay: PlannedStay {
        edit.original
    }
}

/// The same explanation reaches the UI if the prompt changes while visible
/// or the traveler taps Confirm before the observation arrives.
public struct MoveReview: Sendable {
    public let displayed: MovePrompt
    public let change: Change

    /// Only a fully checked move can be offered for a new confirmation.
    public var replacement: MovePrompt? {
        switch change {
            case let .revised(prompt): prompt
            case .needsInput, .neighborsChanged, .conflict, .invalid, .removed, .reset: nil
        }
    }

    public enum Change: Sendable {
        case revised(MovePrompt)
        case needsInput(PlannedStayEdit)
        case neighborsChanged(candidates: [PlannedStay])
        case conflict(local: PlannedStayEdit, accepted: [PlannedStay], alternatives: [PlannedStay])
        case invalid(PlannedStay.ID, PlannedStay.ValidationError)
        case removed(PlannedStay.ID)
        case reset
    }
}

public enum MoveStatus: Sendable {
    case ready
    case needsReview(MoveReview)
}

public enum MoveDismissal {
    case dismissed
    case alreadyAccepted(Commit)
}

/// Proposed WhereCore interface for an existing child editor. The editor
/// retains its live inputs across prompts. Only fresh confirmation can approve
/// a revised move. If acceptance already won, dismissal returns its receipt.
@MainActor
public protocol SharedDaySheet: AnyObject {
    var movesNext: Bool { get set }

    func showLatestChanges() async throws
    func previewMove() async throws -> MovePrompt
    func observe(_ prompt: MovePrompt) -> Observation<MoveStatus>

    /// Call exactly one handler after resolving the attempt. A thrown error calls neither.
    func confirm(
        _ prompt: MovePrompt,
        accepted: @MainActor (Commit) -> Void,
        needsReview: @MainActor (MoveReview) -> Void,
    ) async throws

    func dismiss(_ prompt: MovePrompt) async throws -> MoveDismissal
}

// This example omits manual days, evidence files, device registration history,
// generation changes and the implementation of migrations.
