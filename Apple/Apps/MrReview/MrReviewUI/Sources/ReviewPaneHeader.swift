import SFSafeSymbols
import SwiftUI

struct ReviewPaneHeader: View {
    let focus: ReviewPane
    let hasDiscussion: Bool
    var hasThread = false
    let reviews: [PaneChoice]
    let selected: UUID?
    let motion: PaneMotion
    let visit: (ReviewPane) -> Void
    let choose: (UUID) -> Void
    let close: (ReviewPane) -> Void

    @Environment(\.reviewStyle) private var style

    var body: some View {
        let metrics = style.paneHeader
        let trail = paneTrail
        HStack(spacing: 0) {
            PanePath(trail: trail, label: label, visit: visit)
            Spacer(minLength: metrics.gap)
            if selected != nil {
                OpenReviewsMenu(reviews: reviews, trail: trail, choose: choose)
                ClosePaneButton(pane: trail.last, close: close)
            }
        }
        .font(metrics.icon)
        .foregroundStyle(style.deck.ink)
        .padding(.leading, metrics.leading)
        .padding(.trailing, metrics.trailing)
        .frame(maxWidth: selected == nil ? style.deck.maximumLibraryWidth : .infinity)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .modifier(PaneSwipe(motion: motion, trail: trail, visit: visit, choose: choose))
    }

    private var paneTrail: PaneTrail {
        PaneTrail(
            focus: focus,
            hasDiscussion: hasDiscussion,
            hasThread: hasThread,
            selected: selected,
            order: reviews.map(\.id),
        )
    }

    private var label: String {
        reviews.first { $0.id == selected }?.label ?? "Review"
    }
}

private struct PanePath: View {
    let trail: PaneTrail
    let label: String
    let visit: (ReviewPane) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !style.paneHeader.compactIcons {
                PaneCrumbs(trail: trail, label: label, format: .full, visit: visit)
                PaneCrumbs(trail: trail, label: label, format: .short, visit: visit)
            }
            PaneCrumbs(trail: trail, label: label, format: .icons, visit: visit)
        }
    }
}

private struct OpenReviewsMenu: View {
    let reviews: [PaneChoice]
    let trail: PaneTrail
    let choose: (UUID) -> Void

    @Environment(\.reviewStyle) private var style

    var body: some View {
        Menu {
            Section("Open reviews") {
                ForEach(reviews) { review in
                    ReviewChoiceButton(review: review, trail: trail, choose: choose)
                }
            }
        } label: {
            Label("Open reviews", systemSymbol: .rectangleStack)
                .labelStyle(.iconOnly)
                .frame(width: style.paneHeader.target, height: style.paneHeader.target)
                .contentShape(.rect)
        }
        .menuOrder(.fixed)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .disabled(reviews.isEmpty)
        .accessibilityValue("\(reviews.count.formatted()) open")
        .help("Open reviews")
    }
}

private struct ReviewChoiceButton: View {
    let review: PaneChoice
    let trail: PaneTrail
    let choose: (UUID) -> Void

    var body: some View {
        Button { choose(review.id) } label: {
            if review.id == trail.selected {
                Label(review.title, systemSymbol: .checkmark)
            } else {
                Text(verbatim: review.title)
            }
        }
        .keyboardShortcut(shortcut)
        .accessibilityAddTraits(review.id == trail.selected ? .isSelected : [])
    }

    private var shortcut: KeyboardShortcut? {
        if review.id == trail.adjacentReview(-1) {
            return KeyboardShortcut(.upArrow, modifiers: [.control, .command])
        }
        if review.id == trail.adjacentReview(1) {
            return KeyboardShortcut(.downArrow, modifiers: [.control, .command])
        }
        return nil
    }
}

private struct ClosePaneButton: View {
    let pane: ReviewPane
    let close: (ReviewPane) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let title = switch pane {
            case .thread: "Close thread"
            case .discussion: "Close discussion"
            case .library, .review: "Close review"
        }
        Button { close(pane) } label: {
            Label(title, systemSymbol: .xmark)
                .labelStyle(.iconOnly)
                .frame(width: style.paneHeader.target, height: style.paneHeader.target)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .keyboardShortcut("w", modifiers: [.control, .command])
        .help(title)
    }
}

private struct PaneCrumbs: View {
    enum Format {
        case full
        case short
        case icons
    }

    let trail: PaneTrail
    let label: String
    let format: Format
    let visit: (ReviewPane) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.paneHeader.gap) {
            ForEach(trail.panes, id: \.self) { pane in
                if pane != .library, format != .icons {
                    Image(systemSymbol: .chevronForward)
                        .font(style.paneHeader.separator)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                PaneCrumb(
                    pane: pane,
                    label: label,
                    format: format,
                    selected: pane == trail.focus,
                    visit: trail.last == .library ? nil : visit,
                )
            }
        }
        .fixedSize()
    }
}

private struct PaneCrumb: View {
    let pane: ReviewPane
    let label: String
    let format: PaneCrumbs.Format
    let selected: Bool
    let visit: ((ReviewPane) -> Void)?

    var body: some View {
        let showLabel = format == .full || (format == .short && pane == .review)
        let caption = PaneCaption(
            title: showLabel ? title : nil,
            symbol: !showLabel || pane == .library ? symbol : nil,
            selected: selected,
        )
        if let visit {
            Button { visit(pane) } label: { caption }
                .buttonStyle(.plain)
                .keyboardShortcut(key, modifiers: [.control, .command])
                .accessibilityLabel(title)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(title)
        } else {
            caption
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var title: String {
        switch pane {
            case .library: "Library"
            case .review: label
            case .discussion: "Discussion"
            case .thread: "Thread"
        }
    }

    private var symbol: SFSymbol {
        switch pane {
            case .library: .house
            case .review: label.hasPrefix("#") ? .arrowTriangleheadBranch : .textDocument
            case .discussion: .bubbleLeftAndBubbleRight
            case .thread: .bubbleLeft
        }
    }

    private var key: KeyEquivalent {
        switch pane {
            case .library: "1"
            case .review: "2"
            case .discussion: "3"
            case .thread: "4"
        }
    }
}

private struct PaneCaption: View {
    let title: String?
    let symbol: SFSymbol?
    let selected: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let metrics = style.paneHeader
        HStack(spacing: metrics.symbolGap) {
            if let symbol {
                Image(systemSymbol: symbol)
            }
            if let title {
                Text(verbatim: title).font(metrics.font)
            }
        }
        .foregroundStyle(selected ? style.deck.ink : style.deck.muted)
        .frame(minWidth: metrics.target, minHeight: metrics.target)
        .overlay(alignment: .bottom) {
            Capsule().fill(Color.accentColor).frame(height: metrics.ruleWidth)
                .padding(.bottom, metrics.ruleInset).opacity(selected ? 1 : 0)
        }
        .contentShape(.rect)
    }
}

#if DEBUG
    #Preview("Card navigation") { ReviewWindowExample() }
#endif
