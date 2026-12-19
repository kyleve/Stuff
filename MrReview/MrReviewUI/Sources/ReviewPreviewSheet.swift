import MrReviewAPI
import SFSafeSymbols
import SwiftUI

extension View {
    func reviewListPreviews(
        _ index: ReviewListIndex,
        navigation: ReviewNavigation,
        open: @escaping (LibraryIdentity) -> Void,
    ) -> some View {
        @Bindable var navigation = navigation
        return environment(\.reviewIndex, index)
            .sheet(item: $navigation.preview) { preview in
                ReviewPreviewSheet(preview: preview, index: index) { identity in
                    navigation.preview = nil
                    open(identity)
                }
            }
    }
}

/// Store just the selected identity in the window. Each refresh supplies the
/// current authorized rows, including while the sheet is visible.
struct ReviewPreviewSheet: View {
    let preview: ReviewPreview
    let index: ReviewListIndex
    let open: (LibraryIdentity) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if preview.page == .changes, let info = index[preview.identity] {
            ReviewBreakdown(info: info) { open(info.id) }
        } else {
            NavigationStack {
                Group {
                    if let info = index[preview.identity] {
                        ReviewPreviewContent(info: info, page: preview.page, open: open)
                    } else {
                        ContentUnavailableView(
                            "Review unavailable",
                            systemSymbol: .exclamationmarkTriangle,
                        )
                    }
                }
                .navigationTitle(preview.page.rawValue)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
    }
}

private struct ReviewPreviewContent: View {
    let info: ReviewListInfo
    let page: ReviewPreview.Page
    let open: (LibraryIdentity) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        List {
            Section {
                Text(verbatim: info.subject?.title ?? info.original)
                    .font(style.sidebar.previewTitle)
                    .accessibilityAddTraits(.isHeader)
            } header: { Text(verbatim: info.source).textCase(nil) }
            if page == .stack {
                StackMembers(info: info, open: open)
            } else {
                FocusPreview(info: info)
            }
            Section {
                Button("Open review") { open(info.id) }
            }
        }
        .listStyle(.insetGrouped)
    }
}

private struct StackMembers: View {
    let info: ReviewListInfo
    let open: (LibraryIdentity) -> Void

    var body: some View {
        if case let .pull(current, registration) = info.id, !info.stack.isEmpty {
            Section(info.stackLabel ?? "Stack") {
                ForEach(info.stack) { member in
                    let title = "#\(member.id.number) · \(ReviewSubject(member.title).title)"
                    if member.id == current {
                        Label(title, systemSymbol: .checkmark).fontWeight(.semibold)
                            .accessibilityValue("Current pull request")
                    } else {
                        Button(title) { open(.pull(member.id, registration)) }
                    }
                }
            }
        } else {
            Text("The stack is no longer available.")
        }
    }
}

private struct FocusPreview: View {
    let info: ReviewListInfo

    var body: some View {
        Section {
            ForEach(info.focus.indices, id: \.self) { position in
                Text(verbatim: info.focus[position]).font(.system(.body, design: .serif))
            }
            if info.focus.isEmpty {
                Text("The focus areas are no longer available.")
            }
        } header: {
            Text(info.focusLabel ?? "Review focus")
        } footer: {
            if info.focusCount > info.focus.count {
                Text(
                    "Showing the first \(info.focus.count). Open the review for all focus areas and their locations.",
                )
            } else {
                Text("Open the review to see the referenced passages and files.")
            }
        }
    }
}

#if DEBUG
    #Preview("Review stack") {
        ReviewPreviewSheet(
            preview: InboxExample.preview(.stack),
            index: InboxExample.index,
            open: { _ in },
        ).reviewRoot()
    }
#endif
