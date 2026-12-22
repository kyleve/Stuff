import SFSafeSymbols
import SwiftUI

/// A stationary disclosure below the panel keeps the close action under the same finger.
struct ElsewhereButton: View {
    let days: Int
    let isExpanded: Bool
    let progress: CGFloat
    let toggle: () -> Void

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let surface = stylesheet.elsewherePanel.rowSurface(paper: stylesheet.card.elsewherePaper)
        let shape = RoundedRectangle(cornerRadius: stylesheet.elsewherePanel.cornerRadius)
        let count = WhereFormat.dayCount(days)
        Button(action: toggle) {
            ElsewhereButtonLabel(count: count, progress: progress)
                .padding(.horizontal, stylesheet.spacing.xxLarge)
                .padding(.vertical, stylesheet.spacing.medium)
                .frame(maxWidth: .infinity, minHeight: stylesheet.elsewherePanel.minimumRowHeight)
                .matteSurface(surface, tint: .primary, in: shape)
        }
        .buttonStyle(CardSurfaceButtonStyle(surface: surface, tint: .primary, shape: shape))
        .accessibilityLabel(String(localized: .primaryElsewhere))
        .accessibilityValue(WhereFormat.elsewhereValue(days: days, isExpanded: isExpanded))
        .accessibilityIdentifier("where_elsewhere_button")
    }
}

private struct ElsewhereButtonLabel: View {
    let count: String
    let progress: CGFloat

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: stylesheet.spacing.regular) {
                Image(systemSymbol: .globeAmericas)
                title
                Spacer()
                days
                ElsewhereChevron(progress: progress)
            }
            VStack(alignment: .leading, spacing: stylesheet.spacing.xSmall) {
                title
                HStack {
                    days
                    Spacer()
                    ElsewhereChevron(progress: progress)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var title: some View {
        Text(String(localized: .primaryElsewhere))
            .font(.system(.headline, design: .serif))
    }

    private var days: some View {
        Text(count)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}

private struct ElsewhereChevron: View {
    let progress: CGFloat
    @Environment(\.stylesheet.elsewherePanel) private var style

    var body: some View {
        Image(systemSymbol: .chevronUp)
            .font(.subheadline.bold())
            .foregroundStyle(.secondary)
            .rotationEffect(.degrees(180 * progress))
            .transaction { transaction in
                if style.recessionScale == nil {
                    transaction.animation = nil
                }
            }
    }
}

#if DEBUG
    #Preview { LocationsView.snapshotPreviews }
#endif
