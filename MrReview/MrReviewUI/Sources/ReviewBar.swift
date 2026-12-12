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

/// The same commands drive menu shortcuts and the persistent actions. Keep
/// their shared scope visible even when the full progress count moves into a menu.
struct ReviewBar: View {
    let state: ReviewBarState

    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Group {
                if style.decisionBar.useMenu {
                    compactMenu
                } else {
                    controls
                }
            }
            .buttonBorderShape(.capsule)
            .padding(.horizontal)
            .padding(.vertical, style.decisionBar.inset)
        }
        .background(.bar)
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                status.fixedSize(horizontal: true, vertical: false)
                Spacer()
                scope.fixedSize(horizontal: true, vertical: false)
                HStack { buttons }.fixedSize(horizontal: true, vertical: false)
            }.fixedSize(horizontal: false, vertical: true)
            HStack {
                VStack(alignment: .leading) { status; scope }
                    .fixedSize(horizontal: true, vertical: false)
                Spacer()
                HStack { buttons }.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading) {
                status
                scope
                HStack { buttons }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// At accessibility sizes a stack of full-size buttons can cover the
    /// passage. Put the full scope on each action inside one native menu.
    private var compactMenu: some View {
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
        .buttonStyle(.bordered)
    }

    private var status: some View {
        Button(action: state.progress) {
            VStack(alignment: .leading) {
                Text(verbatim: state.summary)
                if let path = state.path {
                    Text(verbatim: path).lineLimit(1).truncationMode(.middle)
                }
            }
            .font(ReviewFont.caption)
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Review progress")
        .accessibilityValue([state.path, state.details].compactMap(\.self).joined(separator: " · "))
        .help(state.details)
    }

    @ViewBuilder private var scope: some View {
        if let scope = state.scope {
            Text(verbatim: scope).font(ReviewFont.caption).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var buttons: some View {
        if let skip = state.decisions.skip {
            Button("Skip", action: skip.perform)
                .buttonStyle(.bordered).tint(.primary)
                .help(skip.title)
                .accessibilityLabel(skip.title)
        }
        if let mark = state.decisions.mark {
            Button("Reviewed", systemSymbol: .checkmark, action: mark.perform)
                .buttonStyle(.borderedProminent)
                .help(mark.title)
                .accessibilityLabel(mark.title)
        } else if let next = state.decisions.next {
            Button("Next remaining", systemSymbol: .arrowRight, action: next.perform)
                .buttonStyle(.bordered)
        }
    }
}
