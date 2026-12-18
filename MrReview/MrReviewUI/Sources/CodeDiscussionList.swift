import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeDiscussionList: View {
    let code: CodeReader
    @Environment(\.reviewStyle) private var style
    @State private var query = ""
    @State private var showResolved = false

    var body: some View {
        let tokens = style.conversation
        let index = code.discussion?.filtered(by: query)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: tokens.gap) {
                if index != nil {
                    DiscussionSearch(query: $query)
                }
                GitHubDiscussionStatus(code: code)
                CodeDraftList(code: code)
                if let index {
                    if !index.open.isEmpty {
                        LazyVStack(alignment: .leading, spacing: tokens.detailSpacing) {
                            OpenThreadHeading(count: index.open.count)
                            threads(index.open)
                        }
                    }
                    if !index.activity.isEmpty {
                        ConversationSection(title: "On the PR") {
                            ForEach(index.activity) { CodeMessageView(message: $0) }
                        }
                    }
                    if !index.resolved.isEmpty {
                        if searching {
                            ConversationSection(title: "Resolved · \(index.resolved.count)") {
                                threads(index.resolved)
                            }
                        } else {
                            Button { showResolved.toggle() } label: {
                                HStack {
                                    Text("Resolved · \(index.resolved.count)")
                                    Spacer()
                                    Image(systemSymbol: showResolved ? .chevronDown :
                                        .chevronForward)
                                }
                                .font(tokens.sectionTitle)
                                .foregroundStyle(tokens.metadataColor)
                                .frame(minHeight: tokens.target)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityValue(showResolved ? "Expanded" : "Collapsed")
                            if showResolved {
                                threads(index.resolved)
                            }
                        }
                    }
                    if index.open.isEmpty, index.activity.isEmpty, index.resolved.isEmpty {
                        Text(searching ? "No matching GitHub discussions." :
                            "No GitHub comments yet.")
                            .foregroundStyle(.secondary)
                    }
                }
                privateQuestions
            }
            .padding(.horizontal, tokens.inset)
            .padding(.bottom, tokens.gap)
        }
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await code.refresh() }
        .background(style.deck.surface)
    }

    private var searching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func threads(_ rows: [CodeDiscussionIndex.Row]) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                if row.id != rows.first?.id {
                    Divider()
                }
                CodeThreadSummary(code: code, row: row)
            }
        }
    }

    @ViewBuilder private var privateQuestions: some View {
        if let state = code.state, !state.questions.isEmpty {
            ConversationSection(title: "Private questions") {
                ForEach(state.questions) { exchange in
                    Button { code.open(.exchange(exchange.id)) } label: {
                        VStack(alignment: .leading, spacing: style.conversation.spacing) {
                            Text(verbatim: exchange.question.anchor.label)
                                .font(style.conversation.label)
                                .foregroundStyle(.tint)
                            ReviewExcerpt(source: exchange.question.text, navigationLabel: true)
                                .lineLimit(3)
                            if let issue = exchange.issue {
                                Text(verbatim: issue)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct OpenThreadHeading: View {
    let count: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        let title = Text("Open threads · \(count)").font(tokens.sectionTitle)
            .accessibilityAddTraits(.isHeader)
        let order = Text("Latest first").font(tokens.metadata)
            .foregroundStyle(tokens.metadataColor)
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                title
                Spacer()
                order
            }
            VStack(alignment: .leading, spacing: tokens.detailSpacing) {
                title
                order
            }
        }
    }
}

private struct DiscussionSearch: View {
    @Binding var query: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.conversation
        HStack(spacing: tokens.spacing) {
            Image(systemSymbol: .magnifyingglass).foregroundStyle(tokens.metadataColor)
            TextField("Find a thread or file", text: $query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button("Clear search", systemSymbol: .xmarkCircleFill) { query = "" }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: tokens.target, minHeight: tokens.target)
            }
        }
        .font(ReviewFont.callout)
        .padding(.horizontal, tokens.surfaceInset)
        .frame(minHeight: tokens.target)
        .background(tokens.fill, in: .rect(cornerRadius: tokens.sourceRadius))
    }
}
