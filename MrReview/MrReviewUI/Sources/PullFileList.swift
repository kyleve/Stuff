import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileList: View {
    let reader: PullReader
    let query: String
    let select: NavigatorSelection
    @Environment(\.libraryNavigation) private var navigation

    private var files: [PullFile] {
        reader.review.diff.files.filter {
            query.isEmpty || $0.path.localizedCaseInsensitiveContains(query)
                || $0.old?.path.localizedCaseInsensitiveContains(query) == true
        }
    }

    var body: some View {
        let selected = reader.review.diff.files.dropFirst(reader.current).first?.id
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
                Section("Changed files") {
                    ForEach(files) { file in
                        Button {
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
                        .id(file.id)
                    }
                }
            }
            .listStyle(.sidebar)
            // Scrolling the diff follows its file in this list. Only a deliberate
            // button action can move the reader in the other direction.
            .onChange(of: selected, initial: true) { old, selected in
                guard let selected, old != selected || reader.current > 0 else { return }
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
            title: SidebarFileNames.name(file.path),
            id: file.id,
            selected: selected,
        ) {
            if let parent = names.parent(file.path) {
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
            } else if reader.ruleFailures[file.id] != nil {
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
