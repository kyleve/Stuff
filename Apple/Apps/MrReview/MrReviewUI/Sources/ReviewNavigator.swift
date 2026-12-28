import BroadwayUI
import SFSafeSymbols
import SwiftUI

typealias NavigatorSelection = (@escaping @MainActor () -> Void) -> Void

/// The PR and its embedded plans have independent search and presentation state.
/// Only file navigators can swap their tree for a rail.
struct ReviewNavigator<Rows: View>: ViewModifier {
    let title: String
    let prompt: String
    var supportsRail = false
    @ViewBuilder let rows: (String, Bool, @escaping NavigatorSelection) -> Rows
    @Environment(\.reviewColumns) private var columns
    @Environment(\.reviewActive) private var active
    @Environment(\.layoutDirection) private var direction
    @Environment(\.reviewStyle) private var style
    @State private var query = ""
    @State private var presenting = false
    @State private var selection: (@MainActor () -> Void)?
    @State private var focusRequested = false
    @FocusState private var searching: Bool

    private var rail: Bool {
        supportsRail && columns?.fileRail == true
    }

    private var canPin: Bool {
        rail ? columns?.canPinRail == true : columns?.canPinTree == true
    }

    private var pinned: Bool {
        columns?.navigatorHidden == false && canPin
    }

    func body(content: Content) -> some View {
        layout(content)
            .tooltipContainer(style: style.navigation.tooltip, bounds: tooltipBounds)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button(
                        pinned ? "Hide \(title)" : title,
                        systemSymbol: .listBullet,
                        action: toggle,
                    )
                }
            }
        #if !targetEnvironment(macCatalyst)
            .background {
                if active {
                    // A hardware keyboard can search even when the toolbar
                    // button would simply hide the currently pinned rail.
                    Button(prompt, action: focus)
                        .keyboardShortcut("j")
                        .frame(width: 0, height: 0)
                        .clipped()
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
            }
        #endif
            .reviewSceneValue(\.reviewNavigator, focus)
            .onChange(of: pinned && !rail) {
                if pinned, !rail, presenting {
                    close()
                }
            }
            .sheet(isPresented: $presenting, onDismiss: {
                let next = selection
                selection = nil
                next?()
            }) {
                sheet
            }
    }

    private var modeAction: (() -> Void)? {
        guard supportsRail else { return nil }
        return switchMode
    }

    private func tooltipBounds(_ proxy: GeometryProxy, _ point: CGPoint) -> CGRect {
        let area = CGRect(origin: .zero, size: proxy.size)
        guard pinned, let columns else { return area }
        let width = rail ? style.columns.rail : columns.treeWidth
        let leading = direction == .rightToLeft ? area.width - point.x : point.x
        guard leading < width else { return area }
        // Leave the row edge available for the pointer. The card itself
        // should sit over the diff, clear of the next file in the list.
        let overlap = style.files[rail: rail].inset + style.navigation.tooltip.geometry.margin
        let edge: CGRectEdge = direction == .rightToLeft ? .maxXEdge : .minXEdge
        return area.divided(atDistance: max(0, width - overlap), from: edge).remainder
    }

    private func layout(_ content: Content) -> some View {
        HStack(spacing: 0) {
            if pinned, let columns {
                VStack(spacing: 0) {
                    NavigatorHeader(
                        title: title,
                        columns: columns,
                        rail: rail,
                        changeMode: modeAction,
                    )
                    destinations(compact: rail, inSheet: false)
                }
                .frame(width: rail ? style.columns.rail : columns.treeWidth)
                Divider()
            }
            // Keep the reader and any pending scroll mounted in every layout.
            content
        }
    }

    private var sheet: some View {
        NavigationStack {
            destinations(compact: false, inSheet: true)
                .tooltipContainer(style: style.navigation.tooltip)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if supportsRail, columns?.canPinRail == true {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Rail", action: pinRail)
                                .accessibilityLabel("Show compact file rail")
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: close)
                    }
                }
        }
    }

    private func destinations(compact: Bool, inSheet: Bool) -> some View {
        VStack(spacing: 0) {
            if !compact {
                CardSearchField(prompt: prompt, query: $query, searching: $searching)
                    .padding(.horizontal, style.sidebar.rowHorizontal)
                    .padding(.vertical, style.sidebar.searchSpacing)
                    .onAppear {
                        if focusRequested {
                            searching = true
                            focusRequested = false
                        }
                    }
            }
            rows(compact ? "" : query, compact) { action in
                searching = false
                if inSheet {
                    // Dismiss before a destination pushes a plan or opens progress.
                    selection = action
                    close()
                } else {
                    action()
                }
            }
        }
        .background(style.deck.surface)
    }

    private func pinRail() {
        columns?.fileRail = true
        columns?.navigatorHidden = false
        close()
    }

    private func switchMode() {
        searching = false
        query = ""
        if rail {
            let expands = columns?.canShowTree(in: style) == true
            columns?.fileRail = false
            presenting = !expands
        } else {
            pinRail()
        }
    }

    private func toggle() {
        if let columns, canPin || (!rail && columns.canShowTree(in: style)) {
            columns.navigatorHidden.toggle()
        } else {
            presenting = true
        }
    }

    private func focus() {
        if presenting || (pinned && !rail) {
            searching = true
        } else {
            focusRequested = true
            // Search must target a mounted field. A narrow window can keep
            // its rail visible behind a temporary, searchable tree.
            if let columns, columns.canShowTree(in: style) {
                if supportsRail {
                    columns.fileRail = false
                }
                columns.navigatorHidden = false
            } else {
                presenting = true
            }
        }
    }

    private func close() {
        focusRequested = false
        searching = false
        presenting = false
    }
}

private struct NavigatorOptions: View {
    let title: String
    @Bindable var columns: ReviewColumns
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Menu {
            Toggle("Wider column", isOn: $columns.wideNavigator)
            Button("Hide \(title)") { columns.navigatorHidden = true }
        } label: {
            Label("Navigation options", systemSymbol: .ellipsis)
                .labelStyle(.iconOnly)
                .font(ReviewFont.body.weight(.semibold))
                .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                .contentShape(.rect)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
    }
}

private struct NavigatorHeader: View {
    let title: String
    let columns: ReviewColumns
    let rail: Bool
    let changeMode: (() -> Void)?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.sidebar.gap) {
            if !rail {
                Text(title).font(style.sidebar.heading)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            if let changeMode {
                NavigatorMode(rail: rail, change: changeMode)
            }
            if !rail {
                NavigatorOptions(title: title, columns: columns)
            }
        }
        .padding(.leading, rail ? 0 : style.sidebar.rowHorizontal)
        .padding(.trailing, rail ? 0 : style.sidebar.highlightInset)
        .frame(maxWidth: .infinity, minHeight: style.navigation.headerHeight)
        .background(style.deck.surface)
        .overlay(alignment: .bottom) {
            if changeMode != nil {
                Divider()
            }
        }
    }
}

#if DEBUG
    #Preview("Files") { PullSnapshots.snapshotPreviews }
#endif
