import SwiftUI

struct ReviewWorkspace: ViewModifier {
    let columns: ReviewColumns
    @AppStorage("review.hideNavigator") private var navigatorHidden = false
    @AppStorage("review.wideNavigator") private var wideNavigator = false
    @AppStorage("review.fileRail") private var fileRail = false
    @AppStorage("review.splitDiff") private var splitPreferred = false
    @State private var restored = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                // Defaults seed new windows. A change in another window must
                // never close a list or rearrange a comparison in this one.
                guard !restored else { return }
                restored = true
                columns.navigatorHidden = navigatorHidden
                columns.wideNavigator = wideNavigator
                columns.fileRail = fileRail
                columns.splitPreferred = splitPreferred
            }
            .onChange(of: columns.navigatorHidden) { navigatorHidden = columns.navigatorHidden }
            .onChange(of: columns.wideNavigator) { wideNavigator = columns.wideNavigator }
            .onChange(of: columns.fileRail) { fileRail = columns.fileRail }
            .onChange(of: columns.splitPreferred) { splitPreferred = columns.splitPreferred }
    }
}

/// The library is shared across reviews. Each reader and discussion keeps
/// its own navigation stack alive until explicitly closed.
struct ReviewSplit<Sidebar: View, Detail: View>: View {
    let navigation: ReviewNavigation
    var shelf: ReviewShelf?
    var index: ReviewListIndex?
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: () -> Detail
    @State private var motion = PaneMotion()
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let columns = navigation.columns
        let hasReview = navigation.selection != nil
        ReviewPaneStack {
            ReviewPaneHeader(
                focus: navigation.focus,
                hasDiscussion: columns.inspecting,
                hasThread: columns.hasThread,
                reviews: (shelf?.open ?? [navigation]).compactMap { $0.choice(in: index) },
                selected: hasReview ? navigation.id : nil,
                motion: motion,
                visit: navigation.visit,
                choose: { shelf?.choose($0) },
                close: close,
            )
        } cards: {
            ReviewDeck(
                focus: navigation.focus,
                hasReview: hasReview,
                hasDiscussion: columns.inspecting,
                hasThread: columns.hasThread,
                columns: columns,
                motion: motion,
                visit: navigation.visit,
            ) {
                NavigationStack { sidebar() }
            } reader: {
                detail()
            } discussion: {
                if let shelf {
                    OpenReaders(shelf: shelf) { branch in
                        DiscussionCard(columns: branch.columns)
                    }
                } else {
                    DiscussionCard(columns: columns)
                }
            } thread: {
                if let shelf {
                    OpenReaders(shelf: shelf) { branch in
                        ThreadCard(columns: branch.columns)
                    }
                } else {
                    ThreadCard(columns: columns)
                }
            }
        }
        // A second background on the cards would extend into the system
        // inset and cover the header when it shares the row with the clock.
        .background(style.deck.background)
        .environment(\.libraryNavigation, navigation)
        .environment(\.reviewShelf, shelf)
    }

    private func close(_ pane: ReviewPane) {
        switch pane {
            case .thread: navigation.columns.activeCode?.closeThread()
            case .discussion: navigation.columns.closeDiscussion()
            case .review:
                if let shelf {
                    shelf.close()
                } else if navigation.canCloseReview() {
                    navigation.selection = nil
                }
            case .library: break
        }
    }
}

extension EnvironmentValues {
    /// A synthetic viewport can supply the regions its host screen doesn't have.
    @Entry var paneHeaderOcclusions: [CGRect]?
}

/// Read the top inset before extending the measurement to include system UI.
/// The same card stack stays mounted as the window changes shape.
private struct ReviewPaneStack<Cards: View>: View {
    @ViewBuilder let header: () -> ReviewPaneHeader
    @ViewBuilder let cards: () -> Cards
    @Environment(\.reviewStyle) private var style
    @Environment(\.paneHeaderOcclusions) private var occlusions

    var body: some View {
        #if targetEnvironment(macCatalyst)
            VStack(spacing: 0) {
                header()
                cards()
            }
        #else
            GeometryReader { safe in
                let extend = safe.safeAreaInsets.top >= style.paneHeader.minimumStatusHeight
                GeometryReader { full in
                    VStack(spacing: 0) {
                        header().padding(insets(safe: safe, full: full))
                        cards()
                    }
                }
                .ignoresSafeArea(.container, edges: extend ? .top : [])
            }
        #endif
    }

    #if !targetEnvironment(macCatalyst)
        private func insets(safe: GeometryProxy, full: GeometryProxy) -> EdgeInsets {
            let top = max(0, full.size.height - safe.size.height)
            guard top > 0 else { return EdgeInsets() }
            return style.paneHeader.insets(
                width: full.size.width,
                top: top,
                occlusions: occlusions ?? full.reservedRegions(kind: .occlusion).map(\.frame),
            )
        }
    #endif
}

struct OpenReaders<Content: View>: View {
    let shelf: ReviewShelf
    @ViewBuilder let content: (ReviewNavigation) -> Content
    @Environment(\.reviewActive) private var available
    @Environment(\.scenePhase) private var scene
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let active = shelf.active
        ZStack {
            ForEach(shelf.open, id: \.id) { branch in
                let visible = active === branch
                let reading = visible && available
                content(branch)
                    .environment(\.libraryNavigation, branch)
                    .environment(\.windowLocation, branch.location)
                    .environment(\.reviewColumns, branch.columns)
                    .environment(
                        \.openingReview,
                        !branch.columns.hasEnteredDeck && style.deck.settle != nil,
                    )
                    .environment(\.reviewActive, reading)
                    .environment(\.scenePhase, reading ? scene : .inactive)
                    .disabled(!visible)
                    .allowsHitTesting(visible)
                    .accessibilityHidden(!visible)
                    .opacity(visible ? 1 : 0)
            }
        }
        .animation(style.deck.settle, value: active.id)
    }
}

private struct ThreadCard: View {
    let columns: ReviewColumns

    var body: some View {
        if case let .code(reader, code) = columns.presentedPanel, let id = code.threadCardID {
            CodeDiscussionView(reader: reader, code: code, threadID: id)
                .id(id)
        }
    }
}

private struct DiscussionCard: View {
    let columns: ReviewColumns

    var body: some View {
        switch columns.presentedPanel {
            case let .plan(reader):
                DiscussionPanel(reader: reader)
                    .environment(\.discussionReader, reader)
                    .id(ObjectIdentifier(reader))
            case let .code(reader, code):
                CodeDiscussionView(reader: reader, code: code)
                    .id(ObjectIdentifier(code))
            case nil:
                EmptyView()
        }
    }
}

/// Register the whole review, including when it switches between reading
/// and comparing. A version change must not dismiss a discussion in progress.
struct ReviewPanelOwner: ViewModifier {
    let panel: ReviewColumns.Panel
    @Environment(\.reviewColumns) private var columns
    @Environment(\.reviewPageID) private var pageID
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear {
                columns?.appeared(owner, panel: panel, pageID: pageID)
            }
            .onDisappear { columns?.disappeared(owner) }
    }
}
