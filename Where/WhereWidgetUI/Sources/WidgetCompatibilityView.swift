import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation
import WidgetKit

/// History-free widget recovery. Opening the app supplies the specific update/verification action.
public struct WidgetCompatibilityView: View {
    private let family: WidgetFamily

    public init(family: WidgetFamily) {
        self.family = family
    }

    public var body: some View {
        WidgetCompatibilityContent(family: family)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(.widgetCompatibilityTitle))
            .accessibilityValue(Text(.widgetCompatibilityMessage))
            .containerBackground(for: .widget) { WidgetCompatibilityBackground(family: family) }
    }
}

private struct WidgetCompatibilityContent: View {
    let family: WidgetFamily

    var body: some View {
        switch family {
            case .accessoryInline:
                Label(String(localized: .widgetCompatibilityTitle), systemSymbol: .lock)
            case .accessoryCircular, .accessoryCorner:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemSymbol: .lock).font(.title3)
                }
            case .accessoryRectangular:
                WidgetCompatibilityRectangularContent()
            case .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                 .systemExtraLargePortrait:
                WidgetCompatibilityHomeContent()
            @unknown default:
                WidgetCompatibilityHomeContent()
        }
    }
}

private struct WidgetCompatibilityRectangularContent: View {
    @Environment(\.widgetStylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.xSmall) {
            Label(String(localized: .widgetCompatibilityTitle), systemSymbol: .lock)
                .font(.caption.weight(.semibold))
            Text(.widgetCompatibilityMessage).font(.caption2)
        }
    }
}

private struct WidgetCompatibilityHomeContent: View {
    var body: some View {
        ViewThatFits(in: .vertical) {
            WidgetCompatibilityHomeMessage()
            Text(.widgetCompatibilityTitle)
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct WidgetCompatibilityHomeMessage: View {
    @Environment(\.widgetStylesheet) private var stylesheet

    var body: some View {
        VStack(spacing: stylesheet.small) {
            Image(systemSymbol: .lock).font(.title3).foregroundStyle(.secondary)
            VStack(spacing: stylesheet.xSmall) {
                Text(.widgetCompatibilityTitle).font(.headline)
                Text(.widgetCompatibilityMessage).font(.caption).foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct WidgetCompatibilityBackground: View {
    let family: WidgetFamily

    var body: some View {
        switch family {
            case .accessoryInline, .accessoryCircular, .accessoryRectangular,
                 .accessoryCorner:
                Color.clear
            case .systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                 .systemExtraLargePortrait:
                Rectangle().fill(.background)
            @unknown default:
                Rectangle().fill(.background)
        }
    }
}

#if DEBUG
    extension WidgetCompatibilityView: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            // Home widgets exercise both themes and the compact large-type fallback. Accessories
            // keep native monochrome styling, so their distinct shapes need only one theme.
            SnapshotCase.cutsheet(
                name: "Home",
                configurations: .componentLightDark + [.init(dynamicType: .accessibility5)],
                referenceGroup: .themes,
                settle: .immediate,
            ) {
                for theme in WhereTheme.allCases {
                    SnapshotPanel(id: .init(rawValue: theme.rawValue), label: theme.title) {
                        Self(family: .systemSmall).frame(width: 150, height: 150)
                            .background(.background)
                            .whereWidgetRoot(theme: theme)
                    }
                }
            }
            SnapshotCase(name: "Inline", configurations: .componentLightDark, settle: .immediate) {
                Self(family: .accessoryInline).frame(width: 180, height: 26).background(.background)
            }
            SnapshotCase(
                name: "Circular",
                configurations: .componentLightDark,
                settle: .immediate,
            ) {
                Self(family: .accessoryCircular).frame(width: 76, height: 76)
                    .background(.background)
            }
            SnapshotCase(
                name: "Rectangular",
                configurations: .componentLightDark,
                settle: .immediate,
            ) {
                Self(family: .accessoryRectangular).frame(width: 180, height: 76)
                    .background(.background)
            }
        }
    }

    #Preview { WidgetCompatibilityView.snapshotPreviews }
#endif
