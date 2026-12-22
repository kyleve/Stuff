import SwiftUI
import WhereWidgetUI
import WidgetKit

/// Which region(s) today already counts for: a small home-screen widget
/// plus inline and circular lock-screen accessories. Content views live in
/// `WhereWidgetUI` so they're covered by the hosted test suite; this wrapper only
/// maps the widget family to a view.
struct TodayWidget: Widget {
    static let kind = "com.stuff.where.widgets.today"
    let appGroupIdentifier: String

    init() {
        appGroupIdentifier = WhereWidgetBuildEnvironment.current().appGroupIdentifier
    }

    init(appGroupIdentifier: String) {
        self.appGroupIdentifier = appGroupIdentifier
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: Self.kind,
            provider: WhereWidgetProvider(appGroupIdentifier: appGroupIdentifier),
        ) { entry in
            TodayWidgetContent(entry: entry)
                .whereWidgetRoot(
                    theme: entry.theme,
                    appearances: entry.snapshot.appearances,
                )
        }
        .configurationDisplayName(String(localized: .widgetGalleryTodayName))
        .description(String(localized: .widgetGalleryTodayDescription))
        .supportedFamilies([.systemSmall, .accessoryInline, .accessoryCircular])
    }
}

#if DEBUG
    #Preview("Inline", as: .accessoryInline) {
        TodayWidget(appGroupIdentifier: "group.com.stuff.where.preview")
    } timeline: {
        WhereWidgetEntry.previewMultiRegion
        WhereWidgetEntry.previewEmpty
        WhereWidgetEntry.previewBlocked
    }

    #Preview("Circular", as: .accessoryCircular) {
        TodayWidget(appGroupIdentifier: "group.com.stuff.where.preview")
    } timeline: {
        WhereWidgetEntry.previewMultiRegion
        WhereWidgetEntry.sample
        WhereWidgetEntry.previewEmpty
        WhereWidgetEntry.previewBlocked
    }
#endif
