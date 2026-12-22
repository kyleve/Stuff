import PeriscopeCore
import WidgetKit

/// Publishes a freshly-computed `WidgetSnapshot` for the widget extension
/// to render, then pokes WidgetKit to reload. Called by `WidgetSnapshotPublisher`
/// after each committed store mutation that can change what a widget shows.
/// Behind a protocol so the publisher can be driven deterministically from
/// tests (same pattern as `LoggingReminderScheduling`).
public protocol WidgetTimelineRefreshing: Sendable {
    /// Persist `snapshot` where the widget process can read it, then ask
    /// WidgetKit to rebuild every timeline.
    func publish(_ snapshot: WidgetSnapshot) async throws

    /// Ask WidgetKit to read again if the verified file still matches the last publication.
    /// Return false when the publisher needs to build a replacement from the store.
    func reloadIfCurrent(_ snapshot: WidgetSnapshot) async -> Bool
}

/// A `WidgetTimelineRefreshing` that does nothing. For SwiftUI previews and
/// tests that need a controller without touching the App Group or
/// `WidgetCenter`.
public struct NoopWidgetTimelineRefresher: WidgetTimelineRefreshing {
    public init() {}

    public func publish(_: WidgetSnapshot) async {}
    public func reloadIfCurrent(_: WidgetSnapshot) async -> Bool {
        true
    }
}

/// Production `WidgetTimelineRefreshing`: writes the snapshot to the shared
/// App Group file (`WidgetSnapshotStore`) and reloads all timelines. Reloads
/// every kind rather than per-kind because all Where widgets render from the
/// same snapshot, so any committed change can affect all of them.
public struct WidgetCenterTimelineRefresher: WidgetTimelineRefreshing {
    private static let logger = WhereLog.widgets(WidgetTimelineRefresherLog.self)
    private let access: AppGroupDataAccess
    private let coordinator: DataCompatibilityCoordinator
    private let admission: DataCompatibilityAdmission
    private let reloader: any WidgetTimelineReloading

    @MainActor
    public init(
        appGroupIdentifier: String,
        coordinator: DataCompatibilityCoordinator,
        admission: DataCompatibilityAdmission,
    ) {
        access = AppGroupDataAccess(appGroupIdentifier: appGroupIdentifier)
        self.coordinator = coordinator
        self.admission = admission
        reloader = WidgetCenterTimelineReloader()
    }

    @_spi(Testing)
    public init(
        access: AppGroupDataAccess,
        coordinator: DataCompatibilityCoordinator,
        admission: DataCompatibilityAdmission,
        reloader: any WidgetTimelineReloading,
    ) {
        self.access = access
        self.coordinator = coordinator
        self.admission = admission
        self.reloader = reloader
    }

    @MainActor
    public func reloadIfCurrent(_ snapshot: WidgetSnapshot) async -> Bool {
        do {
            try coordinator.requireAccess(admission)
            guard try access.readWidgetSnapshot(version: coordinator.version) == snapshot else {
                return false
            }
            reloader.reload()
            return true
        } catch {
            Self.logger.recheckFailed(error: .restricted(.errorDetails, error))
            return false
        }
    }

    @MainActor
    public func publish(_ snapshot: WidgetSnapshot) async throws {
        // Even if access was withdrawn, the widget needs to stop showing its prior history.
        defer { reloader.reload() }
        try coordinator.requireAccess(admission)
        try access.writeWidgetSnapshot(
            snapshot,
            version: coordinator.version,
            domain: admission.domain,
        )
        Self.logger.wroteSnapshot()
    }
}
