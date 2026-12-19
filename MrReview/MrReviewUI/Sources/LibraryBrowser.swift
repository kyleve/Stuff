import SFSafeSymbols
import SwiftUI

enum LibraryTab: Hashable {
    case home
    case all
}

/// Keep the tab bar inside the library so a compact push gives the entire
/// screen to the reader. Both lists route into the same window's detail.
struct LibraryBrowser<Rows: View>: View {
    @Binding var tab: LibraryTab
    @Binding var selection: LibrarySelection?
    @Binding var query: String
    @ViewBuilder let rows: (LibraryTab) -> Rows

    var body: some View {
        TabView(selection: $tab) {
            Tab("Home", systemSymbol: .house, value: LibraryTab.home) {
                LibraryList(selection: $selection) {
                    LibrarySearch(query: $query)
                    rows(.home)
                }
            }
            Tab("All reviews", systemSymbol: .rectangleStack, value: LibraryTab.all) {
                LibraryList(selection: $selection) {
                    LibrarySearch(query: $query)
                    rows(.all)
                }
            }
        }
        .tabViewStyle(.tabBarOnly)
        .tabBarMinimizeBehavior(.never)
        // Keep the tabs inside the library, even when the window can show several cards.
        .environment(\.horizontalSizeClass, .compact)
    }
}

struct LibraryActions: ToolbarContent {
    let tab: LibraryTab
    let open: () -> Void
    let status: InboxStatus
    let access: UUID
    let refresh: @MainActor () async -> Void
    let settings: () -> Void
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewStyle) private var style

    var body: some ToolbarContent {
        #if targetEnvironment(macCatalyst)
            let showsTitle = true
        #else
            // A docked library needs the leading slot for Settings. The tab bar
            // still identifies the selected list when the title gives way.
            let showsTitle = style.deck.compact || navigation?.selection == nil
        #endif
        if showsTitle {
            CardTitle(title: tab == .all ? "All reviews" : "Home")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Open Review Link", systemSymbol: .link, action: open)
                .keyboardShortcut("o")
            InboxRefresh(status: status, refresh: refresh)
                .id(access)
        }
        #if !targetEnvironment(macCatalyst)
            ToolbarItem(placement: showsTitle ? .primaryAction : .topBarLeading) {
                Button("Settings", systemSymbol: .gearshape, action: settings)
            }
        #endif
    }
}

private struct CardTitle: ToolbarContent {
    let title: String
    @Environment(\.reviewStyle) private var style

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Text(verbatim: title)
                .font(style.sidebar.heading)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
        }
        .sharedBackgroundVisibility(.hidden)
    }
}

/// A nested TabView can hide the enclosing navigation bar's search field.
/// Keep the same query available at the top of both lists.
private struct LibrarySearch: View {
    @Binding var query: String
    @FocusState private var searching: Bool

    var body: some View {
        CardSearchField(prompt: "Find a plan or pull request", query: $query, searching: $searching)
            .libraryInsets()
            .listRowBackground(Color.clear)
    }
}

struct CardSearchField: View {
    let prompt: String
    @Binding var query: String
    @FocusState.Binding var searching: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.sidebar.searchInset) {
            Image(systemSymbol: .magnifyingglass).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $query)
                .textFieldStyle(.plain)
                .focused($searching)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !query.isEmpty {
                ClearCardSearch(query: $query)
            }
        }
        .font(ReviewFont.callout)
        .padding(.leading, style.sidebar.indicatorSpacing)
        .padding(.trailing, query.isEmpty ? style.sidebar.indicatorSpacing : 0)
        .frame(minHeight: style.mark.actionSize)
        .background(style.deck.soft, in: RoundedRectangle(cornerRadius: style.sidebar.searchRadius))
    }
}

private struct ClearCardSearch: View {
    @Binding var query: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Button { query = "" } label: {
            Label("Clear search", systemSymbol: .xmarkCircleFill)
                .labelStyle(.iconOnly)
                .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .tint(.secondary)
    }
}

struct LibraryNotice: ViewModifier {
    let notice: OfflineToast?
    let shared: Bool

    func body(content: Content) -> some View {
        // A visible reader owns a shared outage. It cannot report a timeout
        // confined to Home or All reviews, so keep that notice in the sidebar.
        let local = notice != nil && !shared
        content
            .environment(\.offlineToast, notice)
            .transformEnvironment(\.toastOwner) { owner in
                if local {
                    owner = .library
                }
            }
    }
}

struct LibraryList<Rows: View>: View {
    @Binding var selection: LibrarySelection?
    @ViewBuilder let rows: () -> Rows
    @Environment(\.offlineToast) private var offline
    @Environment(\.reviewStyle) private var style
    @Environment(\.toastOwner) private var toastOwner

    var body: some View {
        List(selection: $selection, content: rows)
            .modifier(CardListSurface())
            // Stay above the native tab bar. A visible reader can already own
            // this connection notice when both cards fit in the same window.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if (toastOwner ?? .library) == .library, let offline {
                    offline.padding(.bottom, style.floatingCapsule.clearance)
                }
            }
            .toolbarTitleDisplayMode(.inline)
    }
}

struct CardListSurface: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .listSectionSpacing(0)
            .environment(\.defaultMinListHeaderHeight, 0)
            .scrollContentBackground(.hidden)
            .background(style.deck.surface)
    }
}

struct LibraryHeading: View {
    let title: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Text(verbatim: title)
            .font(style.sidebar.sectionTitle)
            .foregroundStyle(style.deck.ink)
            .textCase(nil)
            .padding(.top, style.sidebar.gap)
            .accessibilityAddTraits(.isHeader)
    }
}

extension MrReviewStylesheet.Sidebar {
    var selectionTint: Color {
        Color.accentColor.opacity(0.13)
    }

    var link: Color {
        Color.accentColor.mix(with: .primary, by: 0.16)
    }

    var metadata: Color {
        Color.primary.opacity(0.66)
    }

    var highlightInset: CGFloat {
        rowHorizontal / 2
    }
}

#if DEBUG
    #Preview("Library") { InboxExample() }
#endif
