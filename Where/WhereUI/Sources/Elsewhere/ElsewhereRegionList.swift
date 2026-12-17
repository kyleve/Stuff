import SFSafeSymbols
import SwiftUI
import WhereCore

struct ElsewhereRegionList: View {
    let presentation: ElsewhereContent.Presentation
    let regions: ElsewhereRegions

    var body: some View {
        Group {
            switch presentation {
                case .panel:
                    // Keep short lists at their natural height. Only overflow needs a scroller.
                    ViewThatFits(in: .vertical) {
                        regions.fixedSize(horizontal: false, vertical: true)
                        scrollingRegions
                    }
                case .standalone:
                    scrollingRegions
            }
        }
        .accessibilityIdentifier("where_elsewhere_list")
    }

    private var scrollingRegions: some View {
        ScrollView { regions }
            .defaultScrollAnchor(.center, for: .alignment)
            .scrollBounceBehavior(.basedOnSize)
    }
}

struct ElsewhereRegions: View {
    let content: ElsewhereModel.Content
    let report: YearReportModel
    let failureMessage: String?
    let retry: () -> Void
    let open: (ElsewhereRegion) -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.spacing.xLarge) {
            if let failureMessage {
                VStack(alignment: .leading, spacing: stylesheet.spacing.small) {
                    Label(failureMessage, systemSymbol: .exclamationmarkIcloud)
                    ElsewhereRetryButton(retry: retry)
                }
            }
            if content.regions.isEmpty {
                EmptyElsewhere()
            } else {
                ElsewhereRegionCards(content: content, report: report, open: open)
            }
        }
        .padding()
        .whereContentRoot()
    }
}

private struct ElsewhereRegionCards: View {
    let content: ElsewhereModel.Content
    let report: YearReportModel
    let open: (ElsewhereRegion) -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        GlassEffectContainer(spacing: stylesheet.spacing.large) {
            VStack(spacing: stylesheet.spacing.large) {
                ForEach(content.regions) { item in
                    ElsewhereRegionLink(item: item, content: content, report: report, open: open)
                }
            }
        }
    }
}

private struct EmptyElsewhere: View {
    var body: some View {
        ContentUnavailableView {
            Label(String(localized: .secondaryEmptyTitle), systemSymbol: .globeAmericas)
        } description: {
            Text(String(localized: .secondaryEmptyDescription))
        }
    }
}

#if DEBUG
    #Preview("Visited regions") {
        ElsewhereView.snapshotPreviews
    }
#endif
