import Foundation
import PeriscopeCore
import RegionKit

/// Owns the published widget snapshot and the policy for when to rebuild it.
///
/// The extension reads only the shared file. Remembering the last successful write
/// lets the app reuse that file on activation and skip GPS updates that would leave
/// today's regions and totals unchanged.
public actor WidgetSnapshotPublisher {
    private let widgetReader: WidgetDataReader
    private let widgetRefresher: any WidgetTimelineRefreshing
    private let attributor: any RegionAttributing
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private let maxAge: TimeInterval

    private var lastPublished: PublishedWidgetSnapshot?

    private struct PublishedWidgetSnapshot {
        let snapshot: WidgetSnapshot
        let publishedAt: Date
    }

    /// On the same calendar day, avoid recomputing the year's totals on each
    /// activation for up to three hours. A timeline reload never extends that window.
    static let defaultMaxAge: TimeInterval = 3 * 60 * 60

    private static let logger = WhereLog.widgets(WidgetSnapshotPublisherLog.self)

    init(
        widgetReader: WidgetDataReader,
        widgetRefresher: any WidgetTimelineRefreshing,
        attributor: any RegionAttributing,
        calendar: Calendar,
        now: @escaping @Sendable () -> Date,
        maxAge: TimeInterval = WidgetSnapshotPublisher.defaultMaxAge,
    ) {
        self.widgetReader = widgetReader
        self.widgetRefresher = widgetRefresher
        self.attributor = attributor
        self.calendar = calendar
        self.now = now
        self.maxAge = maxAge
    }

    /// The widget can still be showing “Open Where” after a temporary failure to verify
    /// access. On activation, ask it to read again even when the file is fresh. If that
    /// file no longer matches, rebuild from the current store instead of replaying history.
    public func refreshIfStale() async {
        if let last = lastPublished {
            let today = calendar.startOfDay(for: now())
            let isFresh = now().timeIntervalSince(last.publishedAt) < maxAge
            if last.snapshot.day == today, isFresh,
               await widgetRefresher.reloadIfCurrent(last.snapshot)
            {
                return
            }
        }
        await publish()
    }

    /// Recompute today's snapshot after a change that can affect the widget.
    /// A failed publication leaves the original store mutation intact.
    func publish() async {
        await Self.logger.measure(.publish, budget: .seconds(2)) {
            let snapshot: WidgetSnapshot
            do {
                snapshot = try await widgetReader.snapshot(asOf: now())
            } catch let error as RecordingPersistenceError {
                // A reset can arrive before the rest of its history. Hide the previous
                // generation until the next import can build the replacement.
                let date = now()
                snapshot = WidgetSnapshot(
                    day: calendar.startOfDay(for: date),
                    year: CalendarDay(from: date, in: calendar).year,
                    dayRegions: [],
                    totals: [:],
                )
                Self.logger.buildFailed(
                    error: .restricted(.errorDetails, error),
                )
            } catch {
                lastPublished = nil
                Self.logger.buildFailed(
                    error: .restricted(.errorDetails, error),
                )
                return
            }

            do {
                try await widgetRefresher.publish(snapshot)
                lastPublished = PublishedWidgetSnapshot(snapshot: snapshot, publishedAt: now())
                Self.logger.published(
                    day: .restricted(.dateTime, dayLogLabel(snapshot.day)),
                    regionCount: .shared(.count, snapshot.dayRegions.count),
                )
            } catch {
                // The last successful write may predate the edit we just failed to publish.
                // Let the next activation or GPS sample retry even within the freshness window.
                lastPublished = nil
                WhereLog.widgets(WidgetTimelineRefresherLog.self)
                    .publishFailed(error: .restricted(.errorDetails, error))
            }
        }
    }

    /// Publish after a single ingested sample, skipping the rebuild + WidgetKit
    /// reload when the sample provably can't change what the widgets show: it
    /// falls on the same calendar day as the last published snapshot *and*
    /// resolves to a region that day already counts. Anything else — a new
    /// region for the day, a sample on a different day, or no prior snapshot —
    /// does a full rebuild. (A GPS sample is timestamped ~now, so it can only
    /// add to its own day; a region already present means the day's regions and
    /// the year totals are both unchanged.)
    func publishAfterIngest(of sample: LocationSample) async {
        if let last = lastPublished {
            let day = calendar.startOfDay(for: sample.timestamp)
            let region = attributor.region(at: sample.coordinate)
            if day == last.snapshot.day, last.snapshot.dayRegions.contains(region) {
                return
            }
        }
        await publish()
    }

    private func dayLogLabel(_ day: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(
            format: "%04d-%02d-%02d",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0,
        )
    }
}
