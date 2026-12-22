import Foundation
import InstallerKit
import RegionKit

/// The named destinations eligible for this installation's region welcomes.
public enum RegionWelcomeScope: String, Codable, Sendable, CaseIterable {
    case all
    case tracked
    case none
}

/// The planner remembers a rule so each new draft uses the current itinerary.
public enum PlannedStayStart: String, Sendable, CaseIterable {
    case today
    case endOfLastStay
}

/// How long a flight remains eligible for the Locations banner after its last observation.
public enum FlightNoticeDuration: Int, Sendable, CaseIterable {
    case hour1 = 1
    case hours3 = 3
    case hours6 = 6
    case hours12 = 12
    case hours24 = 24

    public var timeInterval: TimeInterval {
        Double(rawValue) * 3600
    }
}

/// The app's persisted user intent — onboarding completion, presentation
/// theme, Locations-card visibility, and notification schedules — plus small
/// pieces of UI continuity and acknowledgement state, behind a `KeyValueStore`
/// so production uses `UserDefaults` and tests use an in-memory double.
///
/// `store` is deliberately not defaulted: defaulting it to
/// `UserDefaults.standard` made the real, process-wide defaults the thing you
/// got by *saying nothing*, so a test or preview that omitted it silently read
/// and wrote the host's own settings — leaking state between tests and across
/// runs. Production names `UserDefaults.standard`; everything else names
/// `InMemoryKeyValueStore()`.
///
/// Owns the defaults keys and the `reset()` that returns them to first-install
/// state, so that teardown lives in Core rather than the UI layer. Values are
/// read/written eagerly; callers that need observation (SwiftUI) mirror them in
/// their own observable state.
public final class WherePreferences: UpdatePreferencesStoring, Sendable {
    /// A saved welcome baseline. A nil region requests a greeting after an
    /// explicit developer reset; an absent history requires a quiet first fix.
    public struct LocationWelcomeHistory: Codable, Equatable {
        public let lastRegion: Region?

        public init(lastRegion: Region?) {
            self.lastRegion = lastRegion
        }
    }

    private let store: any KeyValueStore
    private let invalidValue: @Sendable (String) -> Void

    public init(store: any KeyValueStore) {
        self.store = store
        invalidValue = { message in assertionFailure(message) }
    }

    init(
        store: any KeyValueStore,
        invalidValue: @escaping @Sendable (String) -> Void,
    ) {
        self.store = store
        self.invalidValue = invalidValue
    }

    /// Whether first-run onboarding has been completed. Defaults to `false` so
    /// onboarding shows on a fresh install.
    public var hasOnboarded: Bool {
        get { store.bool(forKey: Keys.hasOnboarded.rawValue) }
        set { store.set(newValue, forKey: Keys.hasOnboarded.rawValue) }
    }

    /// Whether Locations cards render recorded GPS fixes inside their region
    /// outlines. Defaults to `true` so the visualization is visible until the
    /// user explicitly turns it off.
    public var showsRecordedLocationDots: Bool {
        get { store.object(forKey: Keys.showsRecordedLocationDots.rawValue) as? Bool ?? true }
        set { store.set(newValue, forKey: Keys.showsRecordedLocationDots.rawValue) }
    }

    /// Missing and unsupported values preserve the original 24-hour duration.
    public var flightNoticeDuration: FlightNoticeDuration {
        get {
            guard let hours = store.object(forKey: Keys.flightNoticeDuration.rawValue) as? Int,
                  let duration = FlightNoticeDuration(rawValue: hours) else { return .hours24 }
            return duration
        }
        set { store.set(newValue.rawValue, forKey: Keys.flightNoticeDuration.rawValue) }
    }

    /// A saved scope takes precedence over the former card toggle. An explicitly
    /// disabled toggle remains off across the upgrade; enabled and new installs welcome all.
    public var regionWelcomeScope: RegionWelcomeScope {
        get {
            if let rawValue = store.object(forKey: Keys.regionWelcomeScope.rawValue) as? String {
                return RegionWelcomeScope(rawValue: rawValue) ?? .none
            }
            return store.object(forKey: Keys.showsLocationWelcome.rawValue) as? Bool == false
                ? .none : .all
        }
        set { store.set(newValue.rawValue, forKey: Keys.regionWelcomeScope.rawValue) }
    }

    struct ArrivalNotificationOptInID: Hashable, Sendable {
        let rawValue: UUID
    }

    /// Absence means Off. Enabling creates a new UUID so an earlier arrival waiting for iOS
    /// permission status cannot post after the user turns alerts off and back on.
    var arrivalNotificationOptInID: ArrivalNotificationOptInID? {
        guard let stored = store
            .object(forKey: Keys.arrivalNotificationsEnabled.rawValue) as? String,
            let uuid = UUID(uuidString: stored)
        else { return nil }
        return ArrivalNotificationOptInID(rawValue: uuid)
    }

    public var arrivalNotificationsEnabled: Bool {
        get { arrivalNotificationOptInID != nil }
        set {
            guard newValue != arrivalNotificationsEnabled else { return }
            if newValue {
                store.set(UUID().uuidString, forKey: Keys.arrivalNotificationsEnabled.rawValue)
            } else {
                store.removeObject(forKey: Keys.arrivalNotificationsEnabled.rawValue)
            }
        }
    }

    /// The device-local presentation theme. Missing and unrecognized values
    /// resolve to Standard so upgrades preserve the app's familiar appearance.
    public var theme: WhereTheme {
        get {
            guard
                let rawValue = store.object(forKey: Keys.theme.rawValue) as? String,
                let theme = WhereTheme(rawValue: rawValue)
            else {
                return .standard
            }
            return theme
        }
        set { store.set(newValue.rawValue, forKey: Keys.theme.rawValue) }
    }

    /// The saved zoom choice for one calendar. Missing or invalid entries are
    /// absent so the caller can use its initial mode. Other calendars stay independent.
    public func calendarOverview(forKey key: CalendarZoomKey) -> Bool? {
        let values = store.object(forKey: Keys.calendarOverview.rawValue) as? [String: Any]
        return values?[key.rawValue] as? Bool
    }

    public func setCalendarOverview(_ overview: Bool, forKey key: CalendarZoomKey) {
        var values = store.object(forKey: Keys.calendarOverview.rawValue) as? [String: Any] ?? [:]
        values[key.rawValue] = overview
        store.set(values, forKey: Keys.calendarOverview.rawValue)
    }

    /// Whether annual estimates, stay planning, and their projections appear.
    /// Defaults to `true` so an existing or fresh install sees the feature until
    /// the user explicitly turns it off. The defaults key retains its original
    /// Locations-only name so an existing choice survives the broader meaning.
    public var showsEstimatedTimeAndPlanning: Bool {
        get {
            store.object(forKey: Keys.showsLocationForecastsOnLocationsTab.rawValue) as? Bool
                ?? true
        }
        set { store.set(newValue, forKey: Keys.showsLocationForecastsOnLocationsTab.rawValue) }
    }

    /// A missing or unrecognized device-local choice keeps new stays starting today.
    public var plannedStayStart: PlannedStayStart {
        get {
            guard let value = store.object(forKey: Keys.plannedStayStart.rawValue) as? String,
                  let start = PlannedStayStart(rawValue: value) else { return .today }
            return start
        }
        set { store.set(newValue.rawValue, forKey: Keys.plannedStayStart.rawValue) }
    }

    /// Whether the daily "log before the day ends" reminder is enabled. Defaults
    /// to `true` so the safety net is active out of the box.
    public var remindersEnabled: Bool {
        get { store.object(forKey: Keys.remindersEnabled.rawValue) as? Bool ?? true }
        set { store.set(newValue, forKey: Keys.remindersEnabled.rawValue) }
    }

    /// Time of day the daily reminder fires.
    public var reminderTime: ReminderTime {
        get {
            ReminderTime(
                hour: store.object(forKey: Keys.reminderHour.rawValue) as? Int
                    ?? ReminderTime.defaultEvening.hour,
                minute: store.object(forKey: Keys.reminderMinute.rawValue) as? Int
                    ?? ReminderTime.defaultEvening.minute,
            )
        }
        set {
            store.set(newValue.hour, forKey: Keys.reminderHour.rawValue)
            store.set(newValue.minute, forKey: Keys.reminderMinute.rawValue)
        }
    }

    /// Whether the daily summary recap notification is enabled. Defaults to
    /// `true` so the year-to-date recap arrives out of the box.
    public var summaryEnabled: Bool {
        get { store.object(forKey: Keys.summaryEnabled.rawValue) as? Bool ?? true }
        set { store.set(newValue, forKey: Keys.summaryEnabled.rawValue) }
    }

    /// Time of day the daily summary fires.
    public var summaryTime: ReminderTime {
        get {
            ReminderTime(
                hour: store.object(forKey: Keys.summaryHour.rawValue) as? Int
                    ?? ReminderTime.defaultMorning.hour,
                minute: store.object(forKey: Keys.summaryMinute.rawValue) as? Int
                    ?? ReminderTime.defaultMorning.minute,
            )
        }
        set {
            store.set(newValue.hour, forKey: Keys.summaryHour.rawValue)
            store.set(newValue.minute, forKey: Keys.summaryMinute.rawValue)
        }
    }

    /// Whether the "you have issues to resolve" notification is enabled, and
    /// whether the unresolved-issue count contributes to the app-icon badge.
    /// Defaults to `true` so the nudge and badge are active out of the box.
    public var issueAlertsEnabled: Bool {
        get { store.object(forKey: Keys.issueAlertsEnabled.rawValue) as? Bool ?? true }
        set { store.set(newValue, forKey: Keys.issueAlertsEnabled.rawValue) }
    }

    /// The user's saved, vendor-neutral diagnostic-reporting choices.
    public var diagnosticReportingConfiguration: DiagnosticReportingConfiguration {
        get { diagnosticReportingConfiguration(isDebugBuild: Self.isDebugBuild) }
        set { setDiagnosticReportingConfiguration(newValue) }
    }

    /// Resolves defaults for an explicit build flavor so both shipping and
    /// developer first-install behavior can be verified in one test process.
    public func diagnosticReportingConfiguration(
        isDebugBuild: Bool,
    ) -> DiagnosticReportingConfiguration {
        let defaults = DiagnosticReportingConfiguration.defaults(isDebugBuild: isDebugBuild)
        switch decodedPreference(
            DiagnosticReportingConfiguration.self,
            forKey: .diagnosticReportingConfiguration,
        ) {
            case .missing:
                return defaults
            case let .value(configuration):
                return configuration
            case .invalid:
                return defaults.withRemoteLoggingOff()
        }
    }

    public func setDiagnosticReportingConfiguration(
        _ configuration: DiagnosticReportingConfiguration,
    ) {
        setEncodedPreference(configuration, forKey: .diagnosticReportingConfiguration)
    }

    /// Generation bookkeeping for the recording-configuration warning. This is UI continuity
    /// state: the live recording policy and authorization remain authoritative.
    public var recordingConfigurationWarningRegistration:
        RecordingConfigurationWarningRegistration
    {
        get {
            switch decodedPreference(
                RecordingConfigurationWarningRegistration.self,
                forKey: .recordingConfigurationWarningRegistration,
            ) {
                case .missing, .invalid:
                    return RecordingConfigurationWarningRegistration()
                case let .value(registration):
                    guard registration.isValid else {
                        invalidValue("Decoded an invalid recording warning registration.")
                        return RecordingConfigurationWarningRegistration()
                    }
                    return registration
            }
        }
        set { setEncodedPreference(newValue, forKey: .recordingConfigurationWarningRegistration) }
    }

    /// Cached update metadata for this installation.
    public var installerUpdates: UpdatePreferences {
        get {
            switch decodedPreference(
                UpdatePreferences.self,
                forKey: .installerUpdates,
            ) {
                case .missing, .invalid:
                    UpdatePreferences(cached: nil)
                case let .value(value): value
            }
        }
        set { setEncodedPreference(newValue, forKey: .installerUpdates) }
    }

    /// GPS border-drift detection threshold in meters. Defaults to 10 km.
    public var driftThresholdMeters: Int {
        get {
            store.object(forKey: Keys.driftThresholdMeters.rawValue) as? Int
                ?? DriftThreshold.default.rawValue
        }
        set { store.set(newValue, forKey: Keys.driftThresholdMeters.rawValue) }
    }

    /// The primary Location-card counts last presented for `year`, or `nil`
    /// when that year has no baseline yet. This is non-authoritative UI
    /// continuity state: the current report remains the source of truth.
    public func lastSeenLocationDayCounts(in year: Int) -> [Region: Int]? {
        guard
            let snapshots = store.object(forKey: Keys.lastSeenLocationDayCounts.rawValue)
            as? [String: [String: Int]],
            let rawCounts = snapshots[String(year)]
        else {
            return nil
        }

        return rawCounts.reduce(into: [:]) { counts, entry in
            guard let region = Region(rawValue: entry.key) else { return }
            counts[region] = entry.value
        }
    }

    /// Replaces the primary Location-card baseline for `year`, retaining the
    /// other years the user has viewed.
    public func setLastSeenLocationDayCounts(_ counts: [Region: Int], in year: Int) {
        var snapshots = store.object(forKey: Keys.lastSeenLocationDayCounts.rawValue)
            as? [String: [String: Int]] ?? [:]
        snapshots[String(year)] = Dictionary(uniqueKeysWithValues: counts.map { region, days in
            (region.rawValue, days)
        })
        store.set(snapshots, forKey: Keys.lastSeenLocationDayCounts.rawValue)
    }

    /// The initial live region or the last dismissed welcome. Missing history
    /// establishes a baseline without presenting a card, including after restore.
    public var locationWelcomeHistory: LocationWelcomeHistory? {
        get {
            switch decodedPreference(LocationWelcomeHistory.self, forKey: .locationWelcomeHistory) {
                case .missing, .invalid:
                    nil
                case let .value(history):
                    history
            }
        }
        set {
            if let newValue {
                setEncodedPreference(newValue, forKey: .locationWelcomeHistory)
            } else {
                store.removeObject(forKey: Keys.locationWelcomeHistory.rawValue)
            }
        }
    }

    var regionArrivalState: RegionArrivalState? {
        get {
            guard case let .value(state) = decodedPreference(
                RegionArrivalState.self,
                forKey: .regionArrivalState,
            ) else { return nil }
            return state
        }
        set {
            if let newValue {
                setEncodedPreference(newValue, forKey: .regionArrivalState)
            } else {
                store.removeObject(forKey: Keys.regionArrivalState.rawValue)
            }
        }
    }

    /// Clear every persisted preference so the next launch behaves like a fresh
    /// install: onboarding shows again, presentation and notification settings
    /// revert to defaults, and UI continuity snapshots are forgotten.
    /// Removing the keys (rather than writing `false`/`0`) lets the
    /// default-valued getters report first-install state again.
    public func reset() {
        for key in Keys.allCases {
            store.removeObject(forKey: key.rawValue)
        }
    }

    /// String-backed so each case *is* its defaults key, and `CaseIterable` so
    /// `reset()` clears every key without a hand-maintained `all` list to keep in
    /// sync — adding a case is all it takes to have it reset.
    private enum Keys: String, CaseIterable {
        case hasOnboarded = "where.hasOnboarded"
        case showsRecordedLocationDots = "where.showsRecordedLocationDots"
        case flightNoticeDuration = "where.flightNoticeDuration"
        case arrivalNotificationsEnabled = "where.arrivalNotificationsEnabled"
        case regionWelcomeScope = "where.regionWelcomeScope"
        case showsLocationWelcome = "where.showsLocationWelcome"
        case theme = "where.theme"
        case calendarOverview = "where.calendarOverview"
        case showsLocationForecastsOnLocationsTab = "where.showsLocationForecastsOnLocationsTab"
        case plannedStayStart = "where.plannedStayStart"
        case remindersEnabled = "where.remindersEnabled"
        case reminderHour = "where.reminderHour"
        case reminderMinute = "where.reminderMinute"
        case summaryEnabled = "where.summaryEnabled"
        case summaryHour = "where.summaryHour"
        case summaryMinute = "where.summaryMinute"
        case issueAlertsEnabled = "where.issueAlertsEnabled"
        case diagnosticReportingConfiguration = "where.diagnostics.configuration"
        case recordingConfigurationWarningRegistration =
            "where.recordingConfigurationWarningRegistration"
        case driftThresholdMeters = "where.driftThresholdMeters"
        case installerUpdates = "where.installerUpdates"
        case lastSeenLocationDayCounts = "where.lastSeenLocationDayCounts"
        case locationWelcomeHistory = "where.locationWelcomeHistory"
        case regionArrivalState = "where.regionArrivalState"
        /// Retained only so a full reset also removes the former acknowledgement.
        case lastWelcomedRegion = "where.lastWelcomedRegion"
    }

    private static var isDebugBuild: Bool {
        #if DEBUG
            true
        #else
            false
        #endif
    }

    private func decodedPreference<Value: Decodable>(
        _ type: Value.Type,
        forKey key: Keys,
    ) -> DecodedPreference<Value> {
        guard let storedValue = store.object(forKey: key.rawValue) else { return .missing }
        guard let data = storedValue as? Data else {
            invalidValue("Invalid persisted value type for \(key.rawValue).")
            return .invalid
        }
        do {
            return try .value(JSONDecoder().decode(type, from: data))
        } catch {
            invalidValue("Could not decode \(key.rawValue): \(error)")
            return .invalid
        }
    }

    private func setEncodedPreference(_ value: some Encodable, forKey key: Keys) {
        do {
            try store.set(JSONEncoder().encode(value), forKey: key.rawValue)
        } catch {
            invalidValue("Could not encode \(key.rawValue): \(error)")
        }
    }

    private enum DecodedPreference<Value> {
        case missing
        case value(Value)
        case invalid
    }
}

extension DiagnosticReportingConfiguration {
    fileprivate func withRemoteLoggingOff() -> Self {
        Self(
            sharesCrashReports: sharesCrashReports,
            sharesSessionReplays: sharesSessionReplays,
            remoteLogging: .off,
        )
    }
}
