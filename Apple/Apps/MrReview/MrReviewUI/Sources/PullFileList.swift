import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileList: View {
    let reader: PullReader
    let query: String
    var rail = false
    let select: NavigatorSelection
    @Environment(\.reviewStyle) private var style
    @State private var tapped: PullFileTree.ID?
    @State private var scrolling = false

    private enum Introduction: Hashable {
        case description
    }

    private var selected: String? {
        // Hold a distant jump's destination until the intermediate rows pass.
        let file = reader.scroll?.position.reviewFile ?? reader.topFile
        if let file, !file.isEmpty || reader.map.hasDescription {
            return file
        }
        // A history disclosure is neither the introduction nor a file.
        // Falling back here would scroll the sidebar to the beginning.
        if file == nil, reader.top != nil {
            return nil
        }
        return reader.map.stops.first?.id
    }

    var body: some View {
        let rows = reader.fileTree.rows(query: query, reader: reader)
        let file = selected
        let path = file.map { reader.fileTree.ancestors(of: $0) } ?? []
        let description = reader.map.hasDescription && query.isEmpty
        let visible = reader.fileTree.visibleID(for: file, query: query, reader: reader)
        let inset = style.files[rail: rail].inset
        let edges = EdgeInsets(top: 0, leading: inset, bottom: 0, trailing: inset)
        ScrollViewReader { proxy in
            List {
                if !rail {
                    FileListExtras(reader: reader, query: query, select: select)
                        .buttonStyle(.plain)
                        .listRowInsets(edges)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                if description {
                    FileIntroduction(rail: rail, selected: file == "") {
                        select { reader.goToDescription(fraction: nil) }
                    }
                    .id(Introduction.description)
                    .listRowInsets(edges)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                Section {
                    ForEach(rows) { row in
                        PullFileButton(
                            row: row,
                            reader: reader,
                            current: file,
                            path: path,
                            rail: rail,
                            searching: !query.isEmpty,
                            scrolling: scrolling,
                            activate: { activate(row) },
                        )
                        .listRowInsets(edges)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
            }
            .modifier(CardListSurface())
            .environment(\.defaultMinListRowHeight, 0)
            .listRowSpacing(0)
            .scrollIndicators(rail ? .hidden : .automatic)
            .onScrollPhaseChange { _, phase in scrolling = phase.isScrolling && phase != .tracking }
            .onChange(of: file, initial: true) { previous, id in
                reader.fileTree.follow(id)
                if previous != id, id == "", description {
                    proxy.scrollTo(Introduction.description)
                }
            }
            // A newly expanded folder must publish its children before the proxy
            // can resolve a file. Use the rendered ID, never delay for layout.
            .onChange(of: visible, initial: true) { old, id in
                defer { tapped = nil }
                guard let id, tapped != id, old != id || file != reader.review.diff.files.first?.id
                else { return }
                proxy.scrollTo(id)
            }
            .onChange(of: rail) {
                if let visible {
                    proxy.scrollTo(visible)
                }
                if file == "", description {
                    proxy.scrollTo(Introduction.description)
                }
            }
        }
    }

    private func activate(_ row: PullFileTree.Row) {
        if let folder = row.folder {
            reader.fileTree.toggle(folder)
        } else if let file = row.file {
            tapped = selected == file.id ? nil : row.id
            select {
                reader.fileTree.reveal(file.id)
                reader.go(reader.destination(file.id))
            }
        }
    }
}

private struct FileIntroduction: View {
    let rail: Bool
    let selected: Bool
    let activate: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let layout = style.files[rail: rail]
        Button(action: activate) {
            HStack(spacing: layout.gap) {
                Image(systemSymbol: .docText)
                Text(rail ? "PR" : "PR description")
            }
            .font(rail ? style.files.rail.countFont : style.files.label)
            .foregroundStyle(selected ? style.files.tint : style.deck.muted)
            .padding(.horizontal, layout.inset)
            .frame(maxWidth: .infinity, minHeight: layout.row, alignment: rail ? .center : .leading)
            .contentShape(.rect)
            .background(
                selected ? style.files.highlight : .clear,
                in: .rect(cornerRadius: layout.radius),
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("PR description")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

enum SidebarFileNames {
    static func name(_ path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }
}
