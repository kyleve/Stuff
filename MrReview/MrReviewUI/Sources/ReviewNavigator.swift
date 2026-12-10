import SFSafeSymbols
import SwiftUI

typealias NavigatorSelection = (@escaping @MainActor () -> Void) -> Void

/// The inbox belongs to the native split view. Keep the second list inside
/// the detail stack so it can close independently of Inbox, and so pushing a
/// plan from a PR gives that plan its own navigator and native Back action.
struct ReviewNavigator<Rows: View>: ViewModifier {
    let title: String
    let prompt: String
    @ViewBuilder let rows: (String, @escaping NavigatorSelection) -> Rows
    @Environment(\.reviewColumns) private var columns
    @State private var query = ""
    @State private var presenting = false
    @State private var selection: (@MainActor () -> Void)?
    @State private var focusRequested = false
    @FocusState private var searching: Bool

    func body(content: Content) -> some View {
        HStack(spacing: 0) {
            if let columns, columns.pinned {
                VStack(spacing: 0) {
                    NavigatorHeader(title: title, columns: columns)
                    destinations
                }
                .frame(width: columns.navigatorWidth)
                Divider()
            }
            // Keep the reader mounted across every width and visibility change.
            content
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button(
                    columns?.pinned == true ? "Hide \(title)" : title,
                    systemSymbol: .listBullet,
                    action: toggle,
                )
                #if !targetEnvironment(macCatalyst)
                .keyboardShortcut("j")
                #endif
            }
        }
        .focusedSceneValue(\.reviewNavigator, focus)
        .sheet(isPresented: $presenting, onDismiss: {
            let next = selection
            selection = nil
            next?()
        }) {
            NavigationStack {
                destinations
                    .navigationTitle(title)
                    .toolbar { Button("Done", action: close) }
            }
        }
    }

    private var destinations: some View {
        VStack(spacing: 0) {
            TextField(prompt, text: $query)
                .textFieldStyle(.roundedBorder)
                .focused($searching)
                .padding()
                .onAppear {
                    if focusRequested {
                        searching = true
                        focusRequested = false
                    }
                }
            rows(query) { action in
                // A choice can push a plan, focus the reader or present
                // Progress. Finish dismissing the phone sheet first.
                if presenting {
                    selection = action
                    close()
                } else {
                    searching = false
                    action()
                }
            }
        }
    }

    private func toggle() {
        if let columns, columns.canPin {
            columns.navigatorHidden.toggle()
        } else {
            presenting = true
        }
    }

    private func focus() {
        if columns?.pinned == true || presenting {
            searching = true
        } else {
            focusRequested = true
            toggle()
        }
    }

    private func close() {
        searching = false
        presenting = false
    }
}

private struct NavigatorHeader: View {
    let title: String
    @Bindable var columns: ReviewColumns

    var body: some View {
        HStack {
            Text(title).font(.headline)
            Spacer()
            Menu {
                Toggle("Wider column", isOn: $columns.wideNavigator)
                Button("Hide \(title)") { columns.navigatorHidden = true }
            } label: {
                Label("Navigation options", systemSymbol: .ellipsisCircle)
                    .labelStyle(.iconOnly)
            }
        }
        .padding([.horizontal, .top])
    }
}
