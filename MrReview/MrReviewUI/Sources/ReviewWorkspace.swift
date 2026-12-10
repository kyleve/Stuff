import SwiftUI

struct ReviewWorkspace: ViewModifier {
    let columns: ReviewColumns
    @AppStorage("review.hideInbox") private var inboxHidden = false
    @AppStorage("review.hideNavigator") private var navigatorHidden = false
    @AppStorage("review.wideNavigator") private var wideNavigator = false
    @AppStorage("review.splitDiff") private var splitPreferred = false
    @State private var restored = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                // Defaults seed new windows. A change in another window must
                // never close a list or rearrange a comparison in this one.
                guard !restored else { return }
                restored = true
                columns.inboxHidden = inboxHidden
                columns.navigatorHidden = navigatorHidden
                columns.wideNavigator = wideNavigator
                columns.splitPreferred = splitPreferred
            }
            .onChange(of: columns.inboxHidden) { inboxHidden = columns.inboxHidden }
            .onChange(of: columns.navigatorHidden) { navigatorHidden = columns.navigatorHidden }
            .onChange(of: columns.wideNavigator) { wideNavigator = columns.wideNavigator }
            .onChange(of: columns.splitPreferred) { splitPreferred = columns.splitPreferred }
    }
}

struct ReviewSplit<Sidebar: View, Detail: View>: View {
    @Bindable var columns: ReviewColumns
    let navigation: ReviewNavigation
    @Environment(\.horizontalSizeClass) private var size
    @Environment(\.reviewStyle) private var style
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        @Bindable var navigation = navigation
        NavigationSplitView(
            columnVisibility: $columns.visibility,
            preferredCompactColumn: $navigation.column,
        ) {
            sidebar().navigationSplitViewColumnWidth(columns.metrics.inbox)
        } detail: {
            detail()
        }
        .navigationSplitViewStyle(.balanced)
        .modifier(ReviewInspector(columns: columns))
        .environment(\.libraryNavigation, navigation)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columns.resized($0) }
        .onChange(of: size, initial: true) { columns.compact = size == .compact }
        .onChange(of: style.columns, initial: true) { columns.metrics = style.columns }
        .onChange(of: style.discussion.marginWidth, initial: true) {
            columns.inspectorWidth = style.discussion.marginWidth
        }
    }
}

struct ReviewInspector: ViewModifier {
    let columns: ReviewColumns
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            // Keep the inspector's NavigationStack outside the detail stack.
            // Otherwise opening a draft can push the editor over the entire diff.
            .inspector(isPresented: columns.inspectorPresentation) {
                Group {
                    switch columns.presentedPanel {
                        case let .plan(reader):
                            DiscussionPanel(reader: reader)
                                .environment(\.discussionReader, reader)
                        case let .code(reader, code):
                            CodeDiscussionView(reader: reader, code: code)
                        case nil:
                            EmptyView()
                    }
                }
                .inspectorColumnWidth(ideal: style.discussion.marginWidth)
                .presentationDetents([.medium, .large])
            }
            .onChange(of: columns.inspecting) { columns.inspectorChanged() }
            .environment(\.reviewColumns, columns)
    }
}

/// Register the whole review, including when it switches between reading
/// and comparing. A version change must not dismiss a discussion in progress.
struct ReviewPanelOwner: ViewModifier {
    let panel: ReviewColumns.Panel
    @Environment(\.reviewColumns) private var columns
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { columns?.appeared(owner, panel: panel) }
            .onDisappear { columns?.disappeared(owner) }
    }
}
