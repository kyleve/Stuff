#if DEBUG
    import Foundation
    import RegionKit
    import WhereCore

    /// Pinned examples shared by the widget previews and the app's gallery previews.
    public enum WidgetPreviewData {
        static let year = 2026
        /// Captures pin Pacific time so this instant always renders the same day.
        private static let day = Date(timeIntervalSince1970: 1_770_000_000)

        public static func snapshot(
            dayRegions: Set<Region> = [.california],
            totals: [Region: Int] = [
                .california: 132,
                .newYork: 41,
                .ontario: 9,
                .europeanUnion: 4,
                .other: 2,
            ],
        ) -> WidgetSnapshot {
            WidgetSnapshot(day: day, year: year, dayRegions: dayRegions, totals: totals)
        }
    }
#endif
