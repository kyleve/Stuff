import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ReviewByline: View {
    let row: ReviewListRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: style.sidebar.indicatorSpacing) {
                ReviewSource(row: row).fixedSize()
                changes.fixedSize()
            }
            VStack(alignment: .leading, spacing: style.sidebar.gap) {
                ReviewSource(row: row)
                changes
            }
        }
        .font(ReviewFont.subheadline)
    }

    @ViewBuilder private var changes: some View {
        if let info = row.info, let primary = info.changes?.primary {
            ReviewCounts(info: info, count: primary)
        }
    }
}

private struct ReviewSource: View {
    let row: ReviewListRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let subtitle = row.info?.draft == true ? row.source + " · Draft" : row.source
        HStack(alignment: .firstTextBaseline, spacing: style.sidebar.gap) {
            Image(systemSymbol: row.symbol)
            byline(subtitle)
                .lineLimit(style.sidebar.detailLines).truncationMode(.middle)
        }
        .foregroundStyle(style.sidebar.metadata)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func byline(_ subtitle: String) -> Text {
        guard let subject = row.subject else { return Text(verbatim: subtitle) }
        let kind = Text(verbatim: subject.kind).fontWeight(.bold)
            .foregroundStyle(style.sidebar.link)
        if let scope = subject.scope {
            let area = Text(verbatim: scope).fontWeight(.medium)
            return Text("\(kind) · \(area) · \(subtitle)")
        }
        return Text("\(kind) · \(subtitle)")
    }
}

private struct ReviewCounts: View {
    let info: ReviewListInfo
    let count: PullChangeCount
    @Environment(\.libraryNavigation) private var navigation

    var body: some View {
        Button {
            navigation?.preview = ReviewPreview(identity: info.id, page: .changes)
        } label: {
            ReviewCountLabel(count: count)
        }
        .accessibilityLabel(
            "Changes, \(count.category), \(count.files) files, \(count.additions) additions, \(count.deletions) deletions",
        )
        .help("Show the change breakdown · \(count.category)")
    }
}

private struct ReviewCountLabel: View {
    let count: PullChangeCount
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let name = count.category == "Configuration" ? "Config" : count.category
        let binary = count.additions == 0 && count.deletions == 0
        HStack(spacing: style.sidebar.gap) {
            if binary || name != "App code" {
                Text(verbatim: binary ? "\(count.files.formatted()) \(name.lowercased())" : name)
                    .foregroundStyle(style.sidebar.metadata)
            }
            if count.additions > 0 {
                Text("+\(count.additions)").foregroundStyle(style.diff.plus)
            }
            if count.deletions > 0 {
                Text("−\(count.deletions)").foregroundStyle(style.diff.minus)
            }
        }
        .fontWeight(.medium)
        .monospacedDigit()
        .contentShape(Rectangle().inset(by: -style.sidebar.spacing))
    }
}

struct ReviewIndicators: View {
    let info: ReviewListInfo
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: style.sidebar.indicatorSpacing) { buttons }.fixedSize()
            VStack(alignment: .leading, spacing: style.sidebar.gap) { buttons }
        }
        .labelStyle(IndicatorLabel(spacing: style.sidebar.gap))
        .font(ReviewFont.subheadline.weight(.medium))
    }

    @ViewBuilder private var buttons: some View {
        if let stack = info.stackLabel {
            Button(stack, systemSymbol: .squareStack) {
                navigation?.preview = ReviewPreview(identity: info.id, page: .stack)
            }
            .foregroundStyle(style.sidebar.link)
        }
        if let focus = info.focusLabel {
            Button(focus, systemSymbol: .scope) {
                navigation?.preview = ReviewPreview(identity: info.id, page: .focus)
            }
            .foregroundStyle(style.mark.tint)
        }
    }
}

private struct IndicatorLabel: LabelStyle {
    let spacing: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: spacing) {
            configuration.icon
            configuration.title
        }
    }
}
