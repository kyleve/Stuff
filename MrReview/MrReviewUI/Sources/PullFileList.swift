import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileList: View {
    let reader: PullReader
    let query: String
    let select: NavigatorSelection
    @Environment(\.libraryNavigation) private var navigation

    @State private var tapped: String?

    private var files: [PullFile] {
        guard !query.isEmpty else {
            let all = reader.review.diff.files
            guard !reader.historyFiles.revisions.isEmpty, !reader.showEverything else { return all }
            return all.filter { !reader.hidesArchive($0.id) }
        }
        return reader.review.diff.files.filter {
            $0.path.localizedCaseInsensitiveContains(query)
                || $0.old?.path.localizedCaseInsensitiveContains(query) == true
        }
    }

    var body: some View {
        // Hold the requested file through intermediate rows of a distant jump.
        let current = reader.scroll?.position.file ?? reader.topFile ?? ""
        let first = reader.review.diff.files.first?.id
        let selected = reader.indices[current] == nil ? first : current
        ScrollViewReader { proxy in
            // The scroll position owns the highlight. Row buttons handle activation,
            // including a second tap on the current file to return to its start.
            List(selection: .constant(selected)) {
                NavigatorProgress(select: select)
                if !reader.review.plans.isEmpty {
                    Section("Plans") {
                        PullPlans(reader: reader) { target in
                            select { navigation?.path.append(.plan(target)) }
                        }
                    }
                }
                if let browser = reader.viewers {
                    ViewerNavigator(
                        browser: browser,
                        query: query,
                        select: select,
                    )
                }
                if query.isEmpty, !reader.historyFiles.revisions.isEmpty, !reader.showEverything {
                    Section { PullHistoryDisclosure(reader: reader) }
                }
                Section("Changed files") {
                    ForEach(files) { file in
                        Button {
                            tapped = selected == file.id ? nil : file.id
                            select { reader.go(reader.destination(file.id)) }
                        } label: {
                            FileDestination(
                                reader: reader,
                                file: file,
                                selected: selected == file.id,
                                names: reader.sidebarNames,
                            )
                        }
                        .buttonStyle(.plain)
                        .tag(file.id)
                    }
                }
            }
            .listStyle(.sidebar)
            // Scrolling the diff follows its file in this list. Only a deliberate
            // button action can move the reader in the other direction.
            .onChange(of: selected, initial: true) { old, selected in
                // A tapped row is already visible. Follow the reader only for
                // movement elsewhere, such as scrolling or a keyboard jump.
                defer { tapped = nil }
                guard let selected, selected != tapped, old != selected || selected != first
                else { return }
                proxy.scrollTo(selected)
            }
        }
    }
}

private struct FileDestination: View {
    let reader: PullReader
    let file: PullFile
    let selected: Bool
    let names: SidebarFileNames

    var body: some View {
        NavigatorDestination(
            title: reader.archiveName(file) ?? SidebarFileNames.name(file.path),
            id: file.id,
            selected: selected,
        ) {
            if let archive = reader.historyFiles[file.id] {
                Text(verbatim: archive.title)
            } else if let parent = names.parent(file.path) {
                Text(verbatim: parent).truncationMode(.middle)
            }
            if let old = file.old?.path, old != file.path {
                Text("From \(old)")
            }
            if let result = reader.classification(file.id) {
                if result.settings || result.level != .regular {
                    Text(result.settings ? "Review settings" : result.level.rawValue.capitalized)
                        .fontWeight(result.level == .critical ? .semibold : .regular)
                }
            } else if reader.section(file.id)?.ruleFailure != nil {
                Text("Rules unavailable")
            }
        }
        .help(file.path)
    }
}

struct SidebarFileNames {
    private let repeated: Set<String>

    init(paths: [String]) {
        repeated = Set(Dictionary(grouping: paths, by: Self.name).filter { $0.value.count > 1 }
            .keys)
    }

    static func name(_ path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    func parent(_ path: String) -> String? {
        guard repeated.contains(Self.name(path)) else { return nil }
        return path.lastIndex(of: "/").map { String(path[...$0]) } ?? "/"
    }
}
