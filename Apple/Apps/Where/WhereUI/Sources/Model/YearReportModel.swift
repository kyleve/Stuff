import BroadwayCore
import Foundation
import Observation
import PeriscopeCore
import RegionKit
import WhereCore
import WherePresentation

/// The scene-scoped presentation model for the selected year: the loaded
/// `YearReport` and everything derived from it (ranking, missing days, the
/// calendar inputs), day-write intents, and the coherent GPS/data-issue assessment
/// shared by notices, correction screens, and actionable badges.
///
/// Unlike `WhereSession` — the always-on coordinator that lives for the whole
/// logged-in lifetime — a `YearReportModel` is created by `MainTabs` only once the
/// real UI is on screen (the launch's `.ready` state) and torn down with it. It
/// owns the store's data-change subscription, started on scene `.active`
/// (`activate()`) and cancelled on background (`deactivate()`), so a headless
/// background relaunch never drives a `refresh()` no UI consumes.
///
/// `services` / `preferences` / `now` / `calendar` are exposed so the
/// view-scoped models a tab builds (`BackupModel`, `RemindersSettingsModel`,
/// `ResolveModel`) can be constructed from the injected `report` without also
/// threading the coordinator through.
@MainActor
@Observable
public final class YearReportModel {
    /// Where the current year's data is in its load lifecycle.
    public enum LoadState: Equatable {
        case idle
        case loading
        case loaded
        /// Carries a typed reason (see `LoadError`) rather than a bare message,
        /// so a caller can branch on *what* failed and tests can match the case.
        case failed(LoadError)
    }

    /// Why the selected year's data isn't available. Holds the underlying
    /// failure's user-presentable `message` as a `String` (not `any Error`) so
    /// `LoadState` stays `Equatable` for the refresh guards and tests, while
    /// still naming which operation failed.
    public enum LoadError: Error, Equatable {
        /// Loading the year report failed.
        case reportUnavailable(message: String)
        /// Clearing the selected year failed.
        case clearFailed(message: String)

        /// The underlying failure's user-presentable description.
        public var message: String {
            switch self {
                case let .reportUnavailable(message), let .clearFailed(message):
                    message
            }
        }
    }

    /// Identity of the inputs a data-issue scan depends on; see
    /// `dataIssueScanInputs`.
    struct DataIssueScanInputs: Equatable {
        let year: Int
        let report: YearReport?
        let driftThreshold: DriftThreshold
        /// Bumped by `rescanForIssues()` so a manual "Find issues now" re-keys
        /// the inputs and reloads the Resolve list even when nothing else
        /// (year / report / threshold) changed.
        let manualScanTrigger: EventTrigger
        let evidenceRevision: UUID
        let scanRevision: UUID?
        let scanError: String?
    }

    /// Incremented by `rescanForIssues()`; folded into `dataIssueScanInputs` so a
    /// forced rescan reloads the Resolve list. Observed (so the `.task(id:)`
    /// re-fires), never persisted.
    private var manualScanTrigger = EventTrigger()
    private var evidenceRevision = UUID()
    private var scanRequestID = UUID()
    private var isActive = false
    private var lifecycleRevision = UUID()
    private var reportRequestSequence: UInt64 = 0

    private struct LoadedYear {
        let details: YearReportDetails
        let primaryRegionLocations: RegionCardLocations

        init(details: YearReportDetails, previous: LoadedYear?) {
            self.details = details
            let updatedLocations = RegionCardLocations(details: details)
            if
                let previous,
                previous.primaryRegionLocations.pointsByRegion == updatedLocations.pointsByRegion
            {
                primaryRegionLocations = previous.primaryRegionLocations
            } else {
                primaryRegionLocations = updatedLocations
            }
        }
    }

    public private(set) var selectedYear: Int

    /// Keeps future itinerary years reachable through the shared year selector.
    /// Retain the current selection when plans are hidden or deleted.
    var selectableYears: [Int] {
        let currentYear = calendar.component(.year, from: referenceDate)
        let lastPlannedYear = showsEstimatedTimeAndPlanning
            ? forecasts.planning.stays.map(\.departure.latest.year).max() : nil
        let firstYear = min(currentYear - 5, selectedYear)
        let lastYear = max(currentYear, selectedYear, lastPlannedYear ?? currentYear)
        return Array((firstYear ... lastYear).reversed())
    }

    private var loadedYear: LoadedYear?

    public var report: YearReport? {
        loadedYear?.details.report
    }

    /// Recorded GPS points derived from the same store snapshot as `report`.
    var primaryRegionLocations: RegionCardLocations? {
        loadedYear?.primaryRegionLocations
    }

    public private(set) var loadState: LoadState = .idle

    /// Markers, counts and rows share one publication. A failed refresh can
    /// retain the current year's records, including a confirmed empty year.
    private enum EvidenceState {
        case loading
        case loaded([CalendarDay: [Evidence]])
        case failed(any Error, previous: [CalendarDay: [Evidence]]?)

        var records: [CalendarDay: [Evidence]]? {
            switch self {
                case .loading: nil
                case let .loaded(records): records
                case let .failed(_, previous): previous
            }
        }
    }

    private var evidenceState: EvidenceState = .loading
    @ObservationIgnored private var evidenceRequestID = UUID()

    var evidenceByDay: [CalendarDay: [Evidence]] {
        evidenceState.records ?? [:]
    }

    public var evidenceDayKeys: Set<CalendarDay> {
        Set(evidenceByDay.keys)
    }

    var evidenceError: (any Error)? {
        switch evidenceState {
            case let .failed(error, _): error
            case .loading, .loaded: nil
        }
    }

    var isLoadingEvidence: Bool {
        switch evidenceState {
            case .loading: true
            case .loaded, .failed: false
        }
    }

    /// Bytes can change under the same ID and identical metadata. Only the
    /// open detail needs to read them again after a write or reactivation.
    struct AttachmentRevision: Equatable {
        let lifecycle: UUID
        let evidence: UUID
        let year: Int
    }

    var attachmentRevision: AttachmentRevision {
        AttachmentRevision(
            lifecycle: lifecycleRevision,
            evidence: evidenceRevision,
            year: selectedYear,
        )
    }

    var activeAttachmentRevision: AttachmentRevision? {
        isActive ? attachmentRevision : nil
    }

    /// One coherent assessment drives Locations, the review list, and actionable badges.
    public private(set) var dataIssueScan: DataIssueScanResult? {
        didSet {
            // Matching can change without changing a single completed recording.
            guard oldValue?.journeys != dataIssueScan?.journeys else { return }
            flightHistory = FlightHistory(dataIssueScan?.journeys ?? [], calendar: calendar)
        }
    }

    private(set) var flightHistory = FlightHistory()
    public private(set) var dataIssueScanError: String?
    private var recordingDeviceNames: [RecordingDeviceID: String] = [:]
    public private(set) var dataIssueCount = 0

    var flightDayKeys: Set<CalendarDay> {
        Set(flightHistory.byDay.keys.filter { $0.year == selectedYear })
    }

    var correctionReviews: [GPSCorrectionReview] {
        dataIssueScan?.reviews ?? []
    }

    /// Historical pending reviews remain accessible after their live notice expires.
    var hasCorrectionReviews: Bool {
        !correctionReviews.isEmpty
    }

    struct LiveFlightNotice {
        let journey: FlightJourney
        let review: GPSCorrectionReview
    }

    var liveFlightReview: GPSCorrectionReview? {
        liveFlightNotice?.review
    }

    var liveFlightNotice: LiveFlightNotice? {
        guard let scan = dataIssueScan else { return nil }
        let local = FlightAssessment.RecordingSource.device(services.recording.currentDevice.id)
        let cutoff = flightNoticeReferenceDate
            .addingTimeInterval(-flightNoticeDuration.timeInterval)
        let eligible = scan.journeys.filter { journey in
            journey.noticeDate > cutoff && journey.members
                .contains { $0.id.recordingSource == local }
        }
        for journey in eligible.sorted(by: {
            if $0.noticeDate != $1.noticeDate {
                return $0.noticeDate > $1.noticeDate
            }
            return $0.id < $1.id
        }) {
            let ids = Set(journey.members.map(FlightJourney.MemberID.init))
            let reviews = scan.reviews.filter { review in
                review.flights.contains { ids.contains(FlightJourney.MemberID($0)) }
            }
            // Prefer a travel day over a later day with only a reversible exclusion.
            let supported = reviews.filter { review in
                let day = review.day.day
                return journey.members.contains { flight in
                    flight.supportedIntervals.contains {
                        CalendarDay(from: $0.start, in: calendar) <= day
                            && day <= CalendarDay(from: $0.end, in: calendar)
                    }
                }
            }
            if let review = (supported.isEmpty ? reviews : supported).max(by: {
                $0.day.day < $1.day.day
            }) {
                return LiveFlightNotice(journey: journey, review: review)
            }
        }
        return nil
    }

    func flightDeviceLabel(_ flight: FlightAssessment) -> String {
        flightDeviceLabel(flight.id.recordingSource)
    }

    func flightDeviceLabel(_ source: FlightAssessment.RecordingSource) -> String {
        switch source {
            case .legacy:
                return String(localized: .flightStatusDeviceLegacy)
            case let .device(deviceID):
                if deviceID == services.recording.currentDevice.id {
                    return String(localized: .flightStatusDeviceCurrent)
                }
                guard let name = recordingDeviceNames[deviceID] else {
                    return String(localized: .flightStatusDeviceNamed(deviceID.rawValue.uuidString))
                }
                let label = String(localized: .flightStatusDeviceNamed(name))
                let peers = recordingDeviceNames.filter {
                    $0.key != deviceID && $0.key != services.recording.currentDevice.id && $0
                        .value == name
                }
                guard !peers.isEmpty || label == String(localized: .flightStatusDeviceCurrent)
                else { return label }
                // Two recordings may have the same model name and timestamp.
                // Use just enough of the stable identity to distinguish them.
                var length = 4
                let identity = deviceID.rawValue.uuidString
                while peers.keys
                    .contains(where: {
                        $0.rawValue.uuidString.suffix(length) == identity.suffix(length)
                    })
                {
                    length += 1
                }
                return String(localized: .flightStatusDeviceQualified(
                    name,
                    String(identity.suffix(length)),
                ))
        }
    }

    /// The services every read/write funnels through. Exposed so sibling
    /// view-scoped models can be built from the injected `report`.
    let services: WhereServices
    /// Persisted user intent. Exposed for the same reason as `services`.
    let preferences: WherePreferences
    /// Synced planned-stay state and pure forecast projections for the
    /// Locations surfaces.
    let forecasts: LocationForecastModel
    /// The model's notion of "now", forwarded for calendar / missing-day math.
    let now: @Sendable () -> Date

    /// Gregorian calendar in the current time zone — matches the day keys the
    /// aggregator produces in `report.days`, so the missing-day math lines up.
    let calendar: Calendar

    /// Long-lived subscription to `services.dataChangeUpdates()` while the scene
    /// is active. `@ObservationIgnored` (plumbing, not UI state) and
    /// `nonisolated(unsafe)` so `deinit` can cancel it; every other access is on
    /// the main actor, and `deinit` runs with no other live references.
    @ObservationIgnored private nonisolated(unsafe) var dataChangeTask: Task<Void, Never>?
    @ObservationIgnored private nonisolated(unsafe) var reassessmentTask: Task<Void, Never>?
    @ObservationIgnored private nonisolated(unsafe) var flightNoticeExpiryTask: Task<Void, Never>?

    private static let logger = WhereLog.session(YearReportModelLog.self)

    /// Observed mirror of `preferences.driftThresholdMeters`, which isn't itself
    /// observable (`WherePreferences` is a plain defaults wrapper — callers that
    /// need observation mirror it). Kept in sync by the `driftThreshold` setter so
    /// a change re-evaluates dependent views' `body`; without it `ResolutionView`
    /// couldn't key its scan on the threshold and the Resolve list would drift out
    /// of sync with the badge count.
    private var driftThresholdStorage: DriftThreshold

    /// Observed mirror of the persisted Locations-card GPS-dot preference.
    /// `WherePreferences` is intentionally a plain wrapper, so the shared scene
    /// model publishes this value to both the Appearance toggle and Locations.
    private var showsRecordedLocationDotsStorage: Bool

    private var flightNoticeReferenceDate: Date

    var flightNoticeDuration: FlightNoticeDuration {
        didSet {
            guard oldValue != flightNoticeDuration else { return }
            preferences.flightNoticeDuration = flightNoticeDuration
            scheduleFlightNoticeExpiry()
        }
    }

    /// Shared by the mounted tab shell and the Regions editor for this scene.
    private(set) var regionWelcomeScope: RegionWelcomeScope

    /// Observed mirror of the estimated-time and planning visibility preference.
    /// `WherePreferences` is intentionally not observable, so the async intent
    /// below updates every mounted forecast/planning surface immediately.
    public private(set) var showsEstimatedTimeAndPlanning: Bool {
        didSet {
            guard oldValue != showsEstimatedTimeAndPlanning else { return }
            preferences.showsEstimatedTimeAndPlanning = showsEstimatedTimeAndPlanning
        }
    }

    /// Visibility is local presentation state. Saved stays and the synced Home
    /// assumption remain available when estimates are shown again.
    func setEstimatedTimeAndPlanningEnabled(_ isEnabled: Bool) async throws {
        guard isEnabled != showsEstimatedTimeAndPlanning else { return }
        showsEstimatedTimeAndPlanning = isEnabled
    }

    /// Whether Locations cards render their recorded GPS constellations.
    /// Writes persist synchronously and update the visible cards immediately.
    var showsRecordedLocationDots: Bool {
        get { showsRecordedLocationDotsStorage }
        set {
            guard newValue != showsRecordedLocationDotsStorage else { return }
            showsRecordedLocationDotsStorage = newValue
            preferences.showsRecordedLocationDots = newValue
        }
    }

    func updateRegionWelcomeScope(_ scope: RegionWelcomeScope) {
        guard scope != regionWelcomeScope else { return }
        regionWelcomeScope = scope
    }

    func setRegionWelcomeScope(_ scope: RegionWelcomeScope) async {
        await services.regionArrivals.setScope(scope)
        regionWelcomeScope = preferences.regionWelcomeScope
    }

    #if DEBUG
        func resetLocationWelcome() async {
            await services.regionArrivals.resetCard()
        }
    #endif

    /// Persist the GPS drift threshold and refresh the scene's shared assessment.
    public var driftThreshold: DriftThreshold {
        get { driftThresholdStorage }
        set {
            guard newValue != driftThresholdStorage else { return }
            driftThresholdStorage = newValue
            preferences.driftThresholdMeters = newValue.rawValue
            Task { await refreshDataIssueCount(force: true) }
        }
    }

    /// Raw writes re-key mounted reviews even when region totals are equal.
    /// Scan revision/error also propagates deadline and explicit refresh results.
    var dataIssueScanInputs: DataIssueScanInputs {
        DataIssueScanInputs(
            year: selectedYear,
            report: report,
            driftThreshold: driftThreshold,
            manualScanTrigger: manualScanTrigger,
            evidenceRevision: evidenceRevision,
            scanRevision: dataIssueScan?.revision,
            scanError: dataIssueScanError,
        )
    }

    /// Primary/secondary split of the current report, or an empty ranking while
    /// nothing is loaded.
    public var ranking: RegionRanking {
        guard let report else { return RegionRanking(primary: [], secondary: []) }
        return RegionRanking(report: report)
    }

    /// The configured Locations set is independent of the top-two issue-scan ranking.
    var locationRegions: [RegionDays] {
        guard let loadedYear else { return [] }
        return RegionRanking.ranked(report: loadedYear.details.report)
            .filter { loadedYear.details.primaryRegions.contains($0.region) && $0.region != .other }
    }

    var primaryRegionForecasts: [LocationForecast] {
        forecasts.primaryRegionForecasts(in: loadedYear?.details)
    }

    func primaryRegionForecast(for region: Region) -> LocationForecast? {
        forecasts.primaryRegionForecast(for: region, in: loadedYear?.details)
    }

    var elsewhereInput: ElsewhereInput? {
        loadedYear?.details.elsewhereInput
    }

    var elsewhereDayCount: Int {
        elsewhereInput?.dayCount ?? 0
    }

    var hasElsewhere: Bool {
        elsewhereInput?.hasVisits == true
    }

    let elsewhere: ElsewhereModel

    /// Total distinct days with any tracked presence in the loaded year.
    public var trackedDayCount: Int {
        report?.days.count ?? 0
    }

    /// Unlogged days this year (Jan 1 through today), collapsed into ranges, for
    /// the warning banner and the backfill flow. Empty unless viewing the
    /// current year, since past years can't gain "today" coverage. The
    /// derivation lives on `YearReport`; this just supplies "now" + the calendar.
    public var missingDays: [MissingDayRange] {
        report?.missingDayRanges(asOf: now(), calendar: calendar) ?? []
    }

    /// Total number of unlogged days behind `missingDays`.
    public var missingDayCount: Int {
        report?.missingDayCount(asOf: now(), calendar: calendar) ?? 0
    }

    /// The model's notion of "now", forwarded for calendar and missing-day math.
    public var referenceDate: Date {
        now()
    }

    /// Calendar days that still need logging in the loaded year.
    public var missingDayKeys: Set<CalendarDay> {
        report?.missingDayKeys(asOf: now(), calendar: calendar) ?? []
    }

    /// Number of calendar days in the selected year (365, or 366 in a leap
    /// year). Region cards scale their ambient progress bar against this.
    public var daysInSelectedYear: Int {
        calendar.dayCount(ofYear: selectedYear)
    }

    /// Build a report model over an already-assembled service layer. `details`
    /// is the preview/test seam: a non-nil value lands `loadState` at `.loaded`
    /// so `#Preview`s render the same complete snapshot production loads.
    public init(
        services: WhereServices,
        details: YearReportDetails? = nil,
        selectedYear: Int = WhereModel.currentYear,
        preferences: WherePreferences,
        now: @escaping @Sendable () -> Date = { Date() },
    ) {
        self.services = services
        elsewhere = ElsewhereModel(resolver: services.elsewhere, namer: LocationNamer())
        if let details {
            loadedYear = LoadedYear(details: details, previous: nil)
        }
        self.selectedYear = selectedYear
        self.preferences = preferences
        self.now = now
        driftThresholdStorage = DriftThreshold(rawValue: preferences.driftThresholdMeters)
            ?? .default
        showsRecordedLocationDotsStorage = preferences.showsRecordedLocationDots
        flightNoticeDuration = preferences.flightNoticeDuration
        flightNoticeReferenceDate = now()
        regionWelcomeScope = preferences.regionWelcomeScope
        showsEstimatedTimeAndPlanning = preferences.showsEstimatedTimeAndPlanning
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        self.calendar = calendar
        forecasts = LocationForecastModel(services: services, calendar: calendar, now: now)
        loadState = details == nil ? .idle : .loaded
    }

    deinit {
        dataChangeTask?.cancel()
        reassessmentTask?.cancel()
        flightNoticeExpiryTask?.cancel()
    }

    /// Start observing committed writes and pull fresh data. Called by `MainTabs`
    /// when the scene becomes active. Safe to call repeatedly — the subscription
    /// is set up at most once until `deactivate()`.
    public func activate() async {
        regionWelcomeScope = preferences.regionWelcomeScope
        lifecycleRevision = UUID()
        isActive = true
        flightNoticeDuration = preferences.flightNoticeDuration
        scheduleFlightNoticeExpiry()
        observeDataChanges()
        await refreshAll(forceDataIssueCount: true)
    }

    /// Stop observing committed writes. Called by `MainTabs` when the scene goes
    /// to the background, so a backgrounded scene drives no refreshes; the next
    /// `activate()` re-subscribes and pulls (covering the background→foreground
    /// gap).
    public func deactivate() {
        lifecycleRevision = UUID()
        isActive = false
        scanRequestID = UUID()
        reassessmentTask?.cancel()
        reassessmentTask = nil
        flightNoticeExpiryTask?.cancel()
        flightNoticeExpiryTask = nil
        dataChangeTask?.cancel()
        dataChangeTask = nil
    }

    /// Subscribe to the store's data-change signal so the report and the badge
    /// count refresh on any committed write — live GPS ingestion, CloudKit
    /// remote imports, and the scene's own edits. Idempotent.
    func observeDataChanges() {
        guard dataChangeTask == nil else { return }
        // Subscribe synchronously, before spawning the loop, so a write that
        // commits the instant after this returns can't slip its ping in ahead of
        // the subscription.
        let updates = services.dataChangeUpdates()
        dataChangeTask = Task { @MainActor [weak self] in
            for await _ in updates {
                guard let self, !Task.isCancelled else { break }
                evidenceRevision = UUID()
                scanRequestID = UUID()
                await refreshAll(forceDataIssueCount: true)
            }
        }
    }

    public func select(year: Int) async {
        guard year != selectedYear else { return }
        scanRequestID = UUID()
        Self.logger.selectedYear(year: .restricted(.domainValue, year))
        selectedYear = year
        elsewhere.invalidate()
        // Drop the previous year's report so views fall back to their loading
        // state instead of rendering stale data under the new year's label.
        loadedYear = nil
        // Clear the previous year's evidence markers too, so the calendar can't
        // briefly badge the new year's days with the old year's evidence.
        evidenceRequestID = UUID()
        evidenceState = .loading
        dataIssueScan = nil
        dataIssueCount = 0
        dataIssueScanError = nil
        scheduleFlightNoticeExpiry()
        scheduleReassessment()
        await refreshAll(forceDataIssueCount: true)
    }

    /// Refresh the report, forecast, evidence markers, and shared correction
    /// assessment after a committed write or foreground activation.
    func refreshAll(forceDataIssueCount: Bool) async {
        let requestedLifecycle = lifecycleRevision
        await Self.logger.measure(.sceneRefresh, budget: .seconds(3)) {
            await refresh()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
            await forecasts.refresh()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
            await refreshEvidenceDayKeys()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
            await refreshDataIssueCount(force: forceDataIssueCount)
        }
    }

    /// Retry only failed sources. A deactivation during one read invalidates
    /// the whole retry, including work that hasn't started yet.
    func retryCalendarInspection() async {
        guard isActive, !Task.isCancelled else { return }
        let requestedLifecycle = lifecycleRevision
        if loadState.isReportUnavailable {
            await refresh()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
        }
        if evidenceError != nil {
            await refreshEvidenceDayKeys()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
        }
        if dataIssueScanError != nil {
            await rescanForIssues()
            guard requestedLifecycle == lifecycleRevision, !Task.isCancelled else { return }
        }
        if showsEstimatedTimeAndPlanning, forecasts.loadFailure != nil {
            await forecasts.refresh()
        }
    }

    /// An intervening write can supersede a read before the next refresh
    /// reaches this step. Also reject results after switching away and back.
    /// A missing detail invalidates the date list for the whole scene. This
    /// read can supersede the observer's in-flight refresh. Closing the viewer
    /// must not cancel both updates and leave a moved item on the old date.
    func reconcileMissingAttachment(at revision: AttachmentRevision) async {
        await Task { @MainActor in
            guard revision == activeAttachmentRevision else { return }
            await refreshEvidenceDayKeys()
        }.value
    }

    func refreshEvidenceDayKeys() async {
        let revision = attachmentRevision
        let requestID = UUID()
        evidenceRequestID = requestID
        do {
            let records = try await services.evidence.groupedByDay(for: revision.year)
            guard !Task.isCancelled, revision == attachmentRevision, requestID == evidenceRequestID
            else { return }
            switch evidenceState {
                case let .loaded(previous) where previous == records: return
                case .loading, .loaded, .failed: evidenceState = .loaded(records)
            }
        } catch {
            guard !Task.isCancelled, revision == attachmentRevision, requestID == evidenceRequestID
            else { return }
            evidenceState = .failed(error, previous: evidenceState.records)
            Self.logger.evidenceDayKeysLoadFailed(
                year: .restricted(.domainValue, revision.year),
                error: .restricted(.errorDetails, error),
            )
        }
    }

    /// The journal has committed. Keep every newly mounted screen consistent
    /// even if the next read fails. The underlying evidence revision is unchanged.
    func acceptIssueDismissal(id: DataIssueID, year: Int) {
        guard selectedYear == year, let scan = dataIssueScan,
              scan.issues.contains(where: { $0.id == id }) else { return }
        let filtered = scan.dismissingIssue(id: id)
        dataIssueScan = filtered
        dataIssueCount = filtered.issues.count
        evidenceRevision = UUID()
        scheduleFlightNoticeExpiry()
    }

    /// Explicit refresh shares the same publication and deadline scheduling as
    /// live writes. Its token also refreshes an already-open review after failure.
    public func rescanForIssues() async {
        await refreshDataIssueCount(force: true)
        manualScanTrigger.fire()
    }

    /// Reassess raw evidence even if its aggregate region/day set did not change.
    /// A later request, committed write, year switch, or deactivation prevents
    /// an older suspended scan from publishing into the current scene.
    func refreshDataIssueCount(force: Bool) async {
        let requestedYear = selectedYear
        let requestID = UUID()
        scanRequestID = requestID
        do {
            let scan = try await services.resolution.scan(
                year: requestedYear,
                primaryRegions: ranking.primary.map(\.region),
                driftThresholdMeters: Double(driftThreshold.rawValue),
                force: force,
            )
            guard requestedYear == selectedYear, scanRequestID == requestID,
                  !Task.isCancelled else { return }
            dataIssueScan = scan
            dataIssueCount = scan.issues.count
            dataIssueScanError = nil
            scheduleFlightNoticeExpiry()
            scheduleReassessment()
            await refreshRecordingDeviceNames(requestID: requestID, requestedYear: requestedYear)
        } catch is CancellationError {
            return
        } catch {
            guard requestedYear == selectedYear, scanRequestID == requestID else { return }
            dataIssueScanError = error.localizedDescription
            Self.logger.dataIssueScanFailed(error: .restricted(
                .errorDetails,
                error,
            ))
        }
    }

    private func refreshRecordingDeviceNames(requestID: UUID, requestedYear: Int) async {
        do {
            let names = try await services.recording.displayNames()
            guard requestedYear == selectedYear, scanRequestID == requestID,
                  !Task.isCancelled else { return }
            recordingDeviceNames = names
        } catch is CancellationError {
            return
        } catch {
            Self.logger.dataIssueScanFailed(error: .restricted(
                .errorDetails,
                error,
            ))
        }
    }

    /// Expiring the most recent eligible flight also expires every older one.
    /// The banner disappears even if a GPS scan is suspended or fails.
    private func scheduleFlightNoticeExpiry() {
        flightNoticeExpiryTask?.cancel()
        flightNoticeExpiryTask = nil
        let currentDate = now()
        flightNoticeReferenceDate = currentDate
        guard isActive, let notice = liveFlightNotice else { return }
        let deadline = notice.journey.noticeDate
            .addingTimeInterval(flightNoticeDuration.timeInterval)
        let delay = deadline.timeIntervalSince(currentDate)
        flightNoticeExpiryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard let self, !Task.isCancelled else { return }
            scheduleFlightNoticeExpiry()
        }
    }

    /// Only the foreground scene reassesses flight freshness. Recording silence
    /// changes the notice's status and leaves arrival unconfirmed.
    private func scheduleReassessment() {
        reassessmentTask?.cancel()
        reassessmentTask = nil
        let currentDate = now()
        guard isActive, let deadline = dataIssueScan?.nextReassessmentAt else { return }
        let delay = deadline.timeIntervalSince(currentDate)
        reassessmentTask = Task { @MainActor [weak self] in
            do {
                // A slow read may already have outlived its cruise evidence.
                if delay > 0 {
                    try await Task.sleep(for: .seconds(delay))
                }
            } catch is CancellationError {
                return
            } catch {
                Self.logger.dataIssueScanFailed(error: .restricted(
                    .errorDetails,
                    error,
                ))
                return
            }
            guard let self, isActive, !Task.isCancelled else { return }
            // A successful scan schedules its successor before loading device
            // names. It must not cancel its own name lookup in the process.
            reassessmentTask = nil
            await refreshDataIssueCount(force: true)
        }
    }

    public func refresh() async {
        // Capture the year this fetch is for; the model is reentrant while
        // awaiting `yearReportDetails`, so a rapid second `select(year:)` could
        // install a stale report under the newer year's label.
        let requestedYear = selectedYear
        let requestedLifecycle = lifecycleRevision
        reportRequestSequence += 1
        let sequence = reportRequestSequence
        // Only surface the loading state when there's nothing on screen yet — an
        // initial load or a year switch (which nils `report` first). A background
        // refresh keeps the current report visible (no spinner flicker), and the
        // equality guards below make an unrelated commit a no-op.
        if report == nil {
            loadState = .loading
        }
        do {
            let details = try await services.reports.yearReportDetails(
                for: requestedYear,
            )
            guard sequence == reportRequestSequence,
                  requestedYear == selectedYear, requestedLifecycle == lifecycleRevision,
                  !Task.isCancelled else { return }
            let changed = loadedYear?.details != details
            if changed {
                loadedYear = LoadedYear(details: details, previous: loadedYear)
            }
            if loadState != .loaded {
                loadState = .loaded
            }
            if changed {
                Self.logger.reportLoaded(
                    year: .restricted(.domainValue, requestedYear),
                    dayCount: .shared(.count, details.report.days.count),
                )
            }
        } catch {
            guard sequence == reportRequestSequence,
                  requestedYear == selectedYear, requestedLifecycle == lifecycleRevision,
                  !Task.isCancelled else { return }
            loadState = .failed(.reportUnavailable(message: error.localizedDescription))
            Self.logger.reportLoadFailed(
                year: .restricted(.domainValue, requestedYear),
                error: .restricted(.errorDetails, error),
            )
        }
    }

    /// Persist a single manual day. Throws on persistence failure so the caller
    /// (the entry form) can keep itself open and show the error inline.
    ///
    /// Captures an audit trail (`note` + best-effort capture-time GPS) for the
    /// entry. No inline refresh: the committed write pings the store-change
    /// signal, so `observeDataChanges()` re-pulls the report + badge count.
    public func setManualDay(date: Date, regions: Set<Region>, note: String? = nil) async throws {
        let audit = await makeEntryAudit(note: note)
        try await services.journal.addManualDay(date: date, regions: regions, audit: audit)
    }

    /// Persist a manual day range. Throws on persistence failure (see
    /// `setManualDay(date:regions:note:)`). One audit stamps the whole range.
    public func setManualDays(
        from start: Date,
        through end: Date,
        regions: Set<Region>,
        note: String? = nil,
    ) async throws {
        let audit = await makeEntryAudit(note: note)
        try await services.journal.addManualDays(
            from: start,
            through: end,
            regions: regions,
            audit: audit,
        )
    }

    /// Authoritatively set a day's regions, *replacing* whatever was attributed
    /// to it (the Elsewhere "fix this day" path). Throws on persistence failure.
    /// Captures an audit trail (`note` + best-effort capture-time GPS).
    public func overrideDay(date: Date, regions: Set<Region>, note: String? = nil) async throws {
        let audit = await makeEntryAudit(note: note)
        try await services.journal.overrideDay(date: date, regions: regions, audit: audit)
    }

    /// Assemble the audit trail for a manual entry: stamp "now", normalize the
    /// note (blank/whitespace becomes `nil`), and attach a best-effort one-shot
    /// GPS fix for where the entry was made. A missing fix is recorded honestly
    /// (`location == nil`) rather than blocking the entry.
    private func makeEntryAudit(note: String?) async -> ManualEntryAudit {
        let location = await services.ingestor.currentLocation().sample.map { sample in
            CapturedLocation(
                coordinate: sample.coordinate,
                horizontalAccuracy: sample.horizontalAccuracy,
                timestamp: sample.timestamp,
            )
        }
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ManualEntryAudit(
            recordedAt: now(),
            note: (trimmed?.isEmpty ?? true) ? nil : trimmed,
            location: location,
        )
    }

    /// Undo a day's manual override/backfill, restoring the GPS-detected regions
    /// (the relabel "reset to GPS" action). Throws on persistence failure.
    public func clearManualDay(date: Date) async throws {
        try await services.journal.clearManualDay(date: date)
    }

    /// Undo several days' manual overlays in one transaction (the logged-days
    /// list's delete). Throws on persistence failure so the caller can surface
    /// it; the committed write pings the store-change signal, so observers
    /// re-pull without an inline refresh.
    public func clearManualDays(dates: [Date]) async throws {
        try await services.journal.clearManualDays(dates: dates)
    }

    public func clearSelectedYear() async {
        do {
            // The committed write pings the store-change signal, so
            // `observeDataChanges()` re-pulls; no inline refresh needed.
            try await services.journal.clearYear(selectedYear)
        } catch {
            loadState = .failed(.clearFailed(message: error.localizedDescription))
            Self.logger.clearYearFailed(
                year: .restricted(.domainValue, selectedYear),
                error: .restricted(.errorDetails, error),
            )
        }
    }

    /// The days in the loaded report whose presence includes `region`, sorted
    /// ascending (matching `report.days`). Elsewhere uses its resolved projection.
    public func days(in region: Region) -> [DayPresence] {
        guard let report else { return [] }
        return report.days.filter { $0.regions.contains(region) }
    }

    /// The raw coordinates attributed to `region` during the selected year,
    /// grouped by day without Elsewhere's catalog enrichment. Logs and
    /// returns empty on failure — the view renders nothing, but the failure still
    /// surfaces in the log rather than passing silently as "no locations".
    public func locations(in region: Region) async -> [RegionDayLocations] {
        do {
            return try await services.reports.locations(in: region, year: selectedYear)
        } catch {
            Self.logger.locationsLoadFailed(
                region: .restricted(.location, region.rawValue),
                year: .restricted(.domainValue, selectedYear),
                error: .restricted(.errorDetails, error),
            )
            return []
        }
    }

    /// The recorded points for a single calendar `day`, grouped by attributed
    /// region, for the "Fix this day" screen and flight-day detail view maps.
    /// Logs and returns empty on failure (see `locations(in:)`).
    public func locations(onDay day: CalendarDay) async -> [Region: [RegionDayPoint]] {
        do {
            return try await services.reports.locations(onDay: day)
        } catch {
            Self.logger.dayLocationsLoadFailed(
                day: .restricted(.dateTime, day.description),
                year: .restricted(.domainValue, selectedYear),
                error: .restricted(.errorDetails, error),
            )
            return [:]
        }
    }

    /// One representative coordinate per attributed region for the selected year
    /// (the most heavily sampled spot), without Elsewhere's catalog enrichment.
    /// Logs and returns empty on failure (see `locations(in:)`).
    public func representativeCoordinates() async -> [Region: Coordinate] {
        do {
            return try await services.reports.representativeCoordinates(for: selectedYear)
        } catch {
            Self.logger.representativeCoordinatesLoadFailed(
                year: .restricted(.domainValue, selectedYear),
                error: .restricted(.errorDetails, error),
            )
            return [:]
        }
    }
}

#if DEBUG
    @_spi(Testing) extension YearReportModel {
        /// Supply metadata for synchronous calendar previews without seeding files.
        public func setEvidenceByDay(_ records: [CalendarDay: [Evidence]]) {
            evidenceState = .loaded(records)
        }

        /// Inject a badge count for previews/tests without seeding raw samples.
        public func setDataIssueScan(
            _ scan: DataIssueScanResult,
            deviceNames: [RecordingDeviceID: String]? = nil,
        ) {
            if let deviceNames {
                recordingDeviceNames = deviceNames
            }
            dataIssueScan = scan
            dataIssueCount = scan.issues.count
            scheduleFlightNoticeExpiry()
        }

        public func setDataIssueCount(_ count: Int) {
            dataIssueCount = count
        }
    }
#endif
