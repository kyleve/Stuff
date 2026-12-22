// WhereCore using CloudSyncKit · API proposal for review on #754
//
// Read these as excerpts inside WhereCore. No build target includes this file.
// The annotations are proposed macros. Where's existing value types, initializers
// and services stay in scope. Storage, revision metadata and transport stay private.
//
// See WhereDatabase.swift for model registration and opening the store.
// Follow one edit from PlannedStay through MoveSharedDay to PlannedStayCoordinator.
// March 1–10 and 10–20 become March 1–12 and 12–20 in a single Save.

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
    @Owned(compatibility: .requiresVersion(1)) let plannedStays: PlannedStays
    @Owned(compatibility: .requiresVersion(1)) let syncedSettings: SyncedSettings
    @Owned(compatibility: .requiresVersion(1)) let devices: Devices
    @Owned(compatibility: .requiresVersion(1)) let gpsRecording: GPSRecording
    @Owned(compatibility: .requiresVersion(1)) let regions: Regions
}

@SyncedModel
struct PlannedStays {
    /// Members is a typed collection reference. Adding a stay writes its own identity
    /// and membership. Removing the last stay leaves this owner in place.
    @Owned(compatibility: .requiresVersion(1)) let stays: Members<PlannedStay>

    func add(_ stay: PlannedStay) async throws {
        try await SyncContext.current.insert(stay, into: stays)
    }

    /// This rule belongs to the collection. Only these two membership checks
    /// matter here. Other trips may overlap or change independently.
    @Validation(for: MoveSharedDay.self, members: \.stays, onFailure: .reject)
    static func validateMove(_ move: MoveSharedDay, in members: MemberIDs<PlannedStay>) throws {
        guard move.first.id != move.second.id,
              members.contains(move.first.id),
              members.contains(move.second.id)
        else { throw MoveError.invalidParticipants }
    }
}

// MARK: - One stay

/// The default is one winning version per object. Here a new destination should
/// survive an offline extension of the same trip, so we opt into field merging.
/// ID, DateWindow, ValidationError and the throwing initializer are Where's existing types
/// and API. Version 1 is illustrative. Each synced field declares compatibility.
@SyncedModel(.mergeable, deletion: .deleteWins)
struct PlannedStay: Identifiable, Hashable, Codable, Sendable {
    @Identity let id: ID
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let region: Region
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let arrival: DateWindow
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) let departure: DateWindow

    @Validation(\.region, onFailure: .reject)
    static func validateRegion(_ region: Region) throws {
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
    static func validateDates(_ dates: Dates) throws {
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
    let first: PlannedStay
    let second: PlannedStay
    let day: CalendarDay

    /// CloudSyncKit provides a private child context. Both changes must be in place
    /// before it checks both stays, their membership and the shared day.
    func apply() async throws {
        // Require the child opened for this action, even if called inside another edit.
        let context = try SyncContext.current(for: self)
        try await context.edit(first) { $0.departure = .init(exact: day) }
        try await context.edit(second) { $0.arrival = .init(exact: day) }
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

/// Keep just the values the sheet needs while the traveler decides. The context
/// wraps them in a Preview with the revision evidence for this decision.
struct SharedDayPreview: Equatable {
    let edit: PlannedStayEdit
    let originalNeighbor: PlannedStay
}

extension PlannedStays {
    /// Only the departure changes on this path. Use RescheduleStay for
    /// simultaneous changes to both ends and a single-stay edit for an excluded neighbor.
    func previewMove(
        for id: PlannedStay.ID,
        movingTo day: CalendarDay,
    ) async throws -> SharedDayPreview {
        let current = try await SyncContext.current.fetch(stays)
        guard let first = current.first(where: { $0.id == id }) else {
            throw PlannedStayCoordinator.PlanningError.stayNotFound
        }
        let updated = try PlannedStay(
            id: id,
            region: first.region,
            arrival: first.arrival,
            departure: .init(exact: day),
        )
        // Where already finds a unique, exact neighbor and checks its other endpoint.
        let edit = try PlannedStayEdit(replacing: first, with: updated, in: current)
        // Even a deselected next value contains the proposed arrival. Keep
        // the original participant from this same snapshot for the action.
        guard edit.movesNext, let next = edit.next,
              let neighbor = current.first(where: { $0.id == next.id })
        else { throw MoveError.invalidParticipants }
        return SharedDayPreview(edit: edit, originalNeighbor: neighbor)
    }
}

/// Excerpt from the proposed PlannedStayCoordinator. WhereServices injects the
/// admitted root once. A caller reads with try await services.plannedStays.snapshot().
struct PlannedStayCoordinator {
    let root: RootContext

    func snapshot() async throws -> PlanningSnapshot {
        try await root.read(Self.planningSnapshot)
    }

    /// A new member can change this result without changing its owner's revision.
    /// Each update includes availability and origin.
    func observePlanning() -> Observation<PlanningSnapshot> {
        root.observe(Self.planningSnapshot)
    }

    private static func planningSnapshot(_ snapshot: ReadSnapshot) throws -> PlanningSnapshot {
        let account = try snapshot.fetch(Account.self, id: .primary)
        let stays = try snapshot.fetch(account.plannedStays.stays).sorted { lhs, rhs in
            if lhs.arrival.earliest != rhs.arrival.earliest {
                return lhs.arrival.earliest < rhs.arrival.earliest
            }
            return lhs.id.rawValue.uuidString < rhs.id.rawValue.uuidString
        }
        return PlanningSnapshot(stays: stays, homeRegion: account.syncedSettings.forecastHome)
    }

    /// One successful path through WhereCore after store access is ready. In the app
    /// the editor lives across UI events and stays open when a save needs a fresh preview.
    func editTrip(
        stayID: PlannedStay.ID,
        destination: Region,
        newDeparture: CalendarDay,
        confirmBoth: (PlannedStayEdit) async -> Bool,
        undoMove: Bool,
    ) async throws {
        let editor = root.edit()
        var trip = try await editor.draft(PlannedStay.self, id: stayID)
        trip.region = destination
        try editor.update(trip)

        let sheet = editor.edit()
        let account = try await sheet.fetch(Account.self, id: .primary)
        let plan = account.plannedStays
        // Bind a read-only view just for this call. No current sheet during the UI prompt.
        let preview = try await sheet.preview {
            try await plan.previewMove(for: stayID, movingTo: newDeparture)
        }
        guard await confirmBoth(preview.value.edit) else { return }

        let move = MoveSharedDay(
            plan: plan,
            first: preview.value.edit.original,
            second: preview.value.originalNeighbor,
            day: newDeparture,
        )

        // Through the outer Save, recheck the preview against the state just before
        // the action. A new neighbor can change the preview. A new conflict can change
        // a participant's revision even when the preview still looks identical.
        try await sheet.apply(move, checking: preview)
        let accepted = try await sheet.save()

        // Undo both dates together and keep the parent's destination. A delayed Undo
        // cannot pop a different child. An unchanged save returns no commit.
        if undoMove, let accepted {
            try await editor.rollbackLast(expecting: accepted)
        }
        try await editor.save() // First durable publication. No change means no upload.
    }
}

// MARK: - Other branches and their different write policies

@SyncedModel
struct SyncedSettings {
    /// Clearing Home restores historical estimates. Home can be outside primary regions.
    @Synced(compatibility: .requiresVersion(1)) let forecastHome: Region?
}

@SyncedModel
struct Devices {
    @Owned(compatibility: .requiresVersion(1)) let registered: Members<Device>
}

@SyncedModel
struct Device {
    @Identity let id: RecordingDeviceID
    @Synced(compatibility: .requiresVersion(1)) let nickname: String?
    @Owned(compatibility: .requiresVersion(1)) let settings: Settings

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
    @Owned(compatibility: .requiresVersion(1)) let appearance: Appearance?

    /// An unstyled region uses Where's defaults. A saved appearance is complete.
    /// An offline color change can coexist with a new symbol from another phone.
    @SyncedModel(.mergeable)
    struct Appearance {
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let color: RegionColorToken
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let emoji: String
        @Synced(.latestEdit, compatibility: .requiresVersion(1)) let symbolName: RegionSymbol
    }
}

// This example omits manual days, evidence files, device registration history,
// generation changes and the implementation of migrations.
