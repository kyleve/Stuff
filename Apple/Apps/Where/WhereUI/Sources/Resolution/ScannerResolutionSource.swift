import Foundation
import PeriscopeCore
import RegionKit
import WhereCore

/// Loads a scan for consumers that do not share a scene's YearReportModel.
@MainActor
final class ScannerResolutionSource: ResolutionSource {
    private(set) var resolutionState = ResolutionSourceState.idle
    private var requestID = UUID()
    private let scanner: DataIssueScanner
    private let preferences: WherePreferences
    private static let logger = WhereLog.session(ResolveModelLog.self)

    init(scanner: DataIssueScanner, preferences: WherePreferences) {
        self.scanner = scanner
        self.preferences = preferences
    }

    func refreshResolution(year: Int, primaryRegions: [Region]) async {
        guard !Task.isCancelled else { return }
        let request = UUID()
        requestID = request
        // A failed load may retain this report's last successful scan. Clear
        // the previous year before suspending, even when this load is cancelled.
        if resolutionState.year != year {
            resolutionState = .idle
        }
        do {
            let scan = try await scanner.scan(
                year: year,
                primaryRegions: primaryRegions,
                driftThresholdMeters: Double(preferences.driftThresholdMeters),
                force: false,
            )
            guard request == requestID, !Task.isCancelled else { return }
            resolutionState = .loaded(year: year, scan: scan)
        } catch is CancellationError {
            return
        } catch {
            guard request == requestID, !Task.isCancelled else { return }
            resolutionState = .failed(
                year: year,
                message: error.localizedDescription,
                previous: resolutionState.scan,
            )
            Self.logger.dataIssueScanFailed(error: .restricted(
                .errorDetails,
                error,
            ))
        }
    }
}
