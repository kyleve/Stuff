import MrReviewAPI
import SFSafeSymbols
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewBar: ReviewBarState?
}

struct ReviewBarState {
    let path: String?
    let summary: String
    let details: String
    let scope: String?
    let decisions: ReviewDecisions
    let progress: @MainActor () -> Void

    static func scope(page: Bool, folded: Int?) -> String {
        let item = page ? "Whole page" : "Whole file"
        guard let folded else { return item + " including hidden content" }
        guard folded > 0 else { return item }
        let unit = page ? (folded == 1 ? "block" : "blocks") : (folded == 1 ? "line" : "lines")
        return "\(item) · \(folded) folded \(unit)"
    }
}

/// Keep the controls together over the reading column. At large text sizes
/// or in a narrow split, the menu keeps the scope in each command's title.
struct ReviewBar: View {
    let state: ReviewBarState
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Group {
            if style.decisionBar.useMenu {
                ReviewBarMenu(state: state)
            } else {
                ViewThatFits(in: .horizontal) {
                    ReviewCapsule(state: state)
                    ReviewCapsule(state: state).labelStyle(.titleOnly)
                    ReviewBarMenu(state: state)
                }
            }
        }
        .controlSize(.large)
        .buttonBorderShape(.capsule)
        .padding(.horizontal, style.floatingCapsule.margin)
        .padding(.vertical, style.floatingCapsule.clearance)
    }
}

private struct ReviewCapsule: View {
    let state: ReviewBarState
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let bar = style.floatingCapsule
        HStack(spacing: bar.gap) {
            ReviewBarProgress(state: state)
            Spacer(minLength: 0)
            ReviewBarActions(decisions: state.decisions)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: style.decisionBar.maximumWidth)
        .padding(.leading, bar.endInset)
        .padding(.trailing, hasAction ? bar.rim : bar.endInset)
        .padding(.vertical, bar.rim)
        .contentShape(.capsule)
        .glassEffect(.regular, in: .capsule)
    }

    private var hasAction: Bool {
        state.decisions.mark != nil || state.decisions.next != nil
    }
}

private struct ReviewBarActions: View {
    let decisions: ReviewDecisions

    var body: some View {
        if let skip = decisions.skip {
            ReviewSkipButton(skip: skip)
        }
        if let mark = decisions.mark {
            ReviewMarkButton(mark: mark)
        } else if let next = decisions.next {
            Button("Next remaining", systemSymbol: .arrowRight, action: next.perform)
                .buttonStyle(.bordered)
        }
    }
}

private struct ReviewBarMenu: View {
    let state: ReviewBarState

    var body: some View {
        Menu {
            Button(state.summary, action: state.progress)
            if let path = state.path {
                Text(verbatim: path)
            }
            if let skip = state.decisions.skip {
                Button(skip.title, action: skip.perform)
            }
            if let mark = state.decisions.mark {
                Button(mark.title, action: mark.perform)
            } else if let next = state.decisions.next {
                Button(next.title, action: next.perform)
            }
        } label: {
            Label("Review", systemSymbol: .checkmarkCircle)
        }
        .buttonStyle(.glass)
    }
}

private struct ReviewSkipButton: View {
    let skip: ReviewDecisionCommand
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Button(action: skip.perform) {
            Text("Skip")
                .frame(
                    minWidth: style.floatingCapsule.target,
                    minHeight: style.floatingCapsule.target,
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .font(ReviewFont.callout.weight(.medium))
        .foregroundStyle(.secondary)
        .help(skip.title)
        .accessibilityLabel(skip.title)
    }
}

private struct ReviewMarkButton: View {
    let mark: ReviewDecisionCommand

    var body: some View {
        Button("Reviewed", systemSymbol: .checkmark, action: mark.perform)
            .font(ReviewFont.body.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .fixedSize(horizontal: true, vertical: false)
            .help(mark.title)
            .accessibilityLabel(mark.title)
    }
}

private struct ReviewBarProgress: View {
    let state: ReviewBarState

    var body: some View {
        Button(action: state.progress) {
            ReviewBarStatus(state: state)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review progress")
        .accessibilityValue([state.path, state.details, state.scope].compactMap(\.self)
            .joined(separator: " · "))
        .help(state.details)
    }
}

private struct ReviewBarStatus: View {
    let state: ReviewBarState
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.floatingCapsule.labelGap) {
            Text(verbatim: state.summary)
                .font(ReviewFont.subheadline).foregroundStyle(style.deck.muted)
                .monospacedDigit()
            if let path = state.path {
                Text(verbatim: path).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: style.decisionBar.pathWidth, alignment: .leading)
            }
            if let scope = state.scope {
                Text(verbatim: scope)
            }
        }
        .font(ReviewFont.caption)
        .frame(minHeight: style.floatingCapsule.target)
        .contentShape(.rect)
    }
}
