import MrReviewAPI
import SwiftUI

struct ViewerNavigator: View {
    let browser: PullViewerBrowser
    let query: String
    let select: NavigatorSelection

    var body: some View {
        let folders = browser.targets
            .filter {
                $0
                    .kind == .folder &&
                    (query.isEmpty || $0.path.localizedCaseInsensitiveContains(query))
            }
        if !folders.isEmpty {
            Section {
                ForEach(folders, id: \.id) { target in
                    Button { select { browser.show(target) } } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: SidebarFileNames.name(target.path))
                            Text(verbatim: target.path).font(ReviewFont.caption)
                                .foregroundStyle(.secondary)
                        }
                    }.accessibilityHint("Visualize folder")
                }
            } header: {
                LibraryHeading(title: browser.preview ? "Proposed folder views" : "Folder views")
            }
        }
        if let issue = browser.indexIssue {
            Text(verbatim: issue).font(ReviewFont.caption)
        }
        ForEach(browser.warnings, id: \.self) { Text(verbatim: $0).font(ReviewFont.caption) }
    }
}

struct FileViewerButton: View {
    let browser: PullViewerBrowser
    let file: PullFile

    var body: some View {
        let targets = browser.files[file.id] ?? []
        if let first = targets.first {
            if targets.count == 1 {
                Button("Visualize file") { browser.show(first) }.diffPill()
            } else {
                Menu("Visualize file") {
                    ForEach(targets, id: \.id) { target in
                        Button(target.rule) { browser.show(target) }
                    }
                }
            }
        }
    }
}

struct ViewerPresentation: ViewModifier {
    let reader: PullReader
    @Bindable var browser: PullViewerBrowser
    let refresh: UUID?

    func body(content: Content) -> some View {
        content
            .reviewRead(
                id: IndexRead(
                    refresh: refresh,
                    preview: browser.preview,
                    comparison: reader.review.diff.id,
                ),
                priority: .utility,
            ) {
                await browser.refresh()
            }
            .sheet(item: $browser.presented, onDismiss: {
                if let source = browser.openSource, let id = source.fileID {
                    browser.openSource = nil
                    reader.go(reader.destination(id, side: source.side, lines: source.lines))
                }
                let compose = browser.composeAfterDismiss
                browser.composeAfterDismiss = nil
                compose?()

            }) { item in
                ProtocolViewer(reader: reader, browser: browser, item: item, refresh: refresh)
            }
    }

    private struct IndexRead: Equatable {
        let refresh: UUID?
        let preview: Bool
        let comparison: String
    }
}

struct PullViewers: ViewModifier {
    let reader: PullReader
    let refresh: UUID?
    func body(content: Content) -> some View {
        if let browser = reader.viewers {
            content.modifier(ViewerPresentation(reader: reader, browser: browser, refresh: refresh))
        } else {
            content
        }
    }
}
