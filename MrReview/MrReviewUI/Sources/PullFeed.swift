import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFeed: View {
    @Bindable var reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data
    @Environment(\.reviewStyle) private var style
    @State private var wide = false
    @State private var ready = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    PullHeader(reader: reader).id(PullPosition(file: ""))
                        .atTop { reader.top = .init(file: "") }
                    ForEach(reader.entries) { entry in
                        VStack(alignment: .leading, spacing: 0) {
                            section(entry)
                        }
                        .id(entry.id)
                        .atTop { reader.top = entry.id }
                    }
                }
                .scrollTargetLayout()
            }
            .onScrollGeometryChange(for: Bool.self) {
                $0.containerSize.height > 0 && $0.contentSize.height > 0
            } action: { _, value in ready = value }
            .task(id: ready ? reader.scroll?.id : nil) {
                guard ready, let request = reader.scroll else { return }
                proxy.scrollTo(request.position, anchor: .top)
                reader.scroll = nil
            }
        }
        .onGeometryChange(for: Bool.self) { [threshold = style.diff.minimumSplitWidth] in
            $0.size.width >= threshold
        } action: { value in
            wide = value
            reader.setSplit(value && reader.splitPreferred)
        }
        .onChange(of: reader.splitPreferred) { _, enabled in reader.setSplit(wide && enabled) }
        .safeAreaInset(edge: .top, spacing: 0) { strip }
        .toolbar { PullToolbar(reader: reader, wide: wide) }
        .sheet(isPresented: $reader.filesOpen) { PullFileList(reader: reader) }
        .sheet(isPresented: $reader.focusOpen) {
            NavigationStack {
                List {
                    if reader.review.focus.isEmpty {
                        Text("This pull request has no review focus areas.")
                    } else {
                        PullFocusList(reader: reader)
                    }
                }
                .navigationTitle("Review focus")
                .toolbar { Button("Done") { reader.focusOpen = false } }
            }
        }
    }

    private var strip: some View {
        VStack(spacing: 0) {
            if let warning = reader.warning {
                Text(warning).font(.caption)
                if let target = reader.target, let id = target.fileID,
                   let index = reader.indices[id], let side = target.side,
                   let url = reader.source(
                       reader.review.diff.files[index],
                       side: side,
                       lines: target.lines,
                   )
                {
                    Link("Open exact source on GitHub", destination: url)
                }
            }
            ReviewStrip(
                map: reader.map,
                index: reader.current,
                fraction: reader.fraction,
                detail: reader.change,
                jump: { reader.go(reader.destination($0)) },
            )
        }
        .background(.background)
    }

    @ViewBuilder private func section(_ entry: PullReader.Entry) -> some View {
        let file = entry.file
        switch entry.kind {
            case .header:
                PullFileHeader(reader: reader, file: file)
            case .hidden:
                Button("Show file outside focus") { reader.reveal(file.id) }.padding(.horizontal)
            case .image:
                SnapshotComparison(reader: reader, file: file) { try await image(file.id, $0) }
                    .padding()
            case .status:
                PullPatchStatus(reader: reader, file: file)
                    .task(id: reader.requests[file.id]) {
                        await reader.load(file.id) { try await patch(
                            file.id,
                            $0,
                        ) }
                    }
            case let .line(row):
                if row.omitted > 0 {
                    Button("Show \(row.omitted) rows outside focus") { reader.reveal(file.id) }
                        .padding()
                } else {
                    PullCodeRow(reader: reader, row: row)
                }
        }
    }
}

private struct PullToolbar: ToolbarContent {
    @Bindable var reader: PullReader
    let wide: Bool
    var body: some ToolbarContent {
        ToolbarItemGroup {
            if reader.canGoBack {
                Button("Previous location", systemSymbol: .arrowUturnBackward, action: reader.back)
                    .keyboardShortcut("[")
            }
            Button("Files", systemSymbol: .listBullet) { reader.filesOpen = true }
                .keyboardShortcut("j")
            Menu {
                if wide {
                    Toggle("Side by side", isOn: $reader.splitPreferred)
                }
                Button("Review focus") { reader.focusOpen = true }
                Button(reader.only ? "Show full diff" : "Focus only", action: reader.toggleFocus)
                    .disabled(!reader.only && !reader.review.focus
                        .contains { $0.fileID != nil && $0.issue == nil })
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                ShareLink("Share this comparison", item: reader.destination().url)
                Link("Open on GitHub", destination: reader.review.metadata.summary.id.url)
            } label: { Label("Review options", systemSymbol: .ellipsisCircle) }
        }
    }
}

extension View {
    /// After a long jump, SwiftUI can drop the scroll-target visibility
    /// callback as the lazy stack estimates the heights of intervening rows.
    /// Report only the row crossing the reading edge. One point absorbs
    /// subpixel movement while larger patches settle.
    fileprivate func atTop(action: @escaping () -> Void) -> some View {
        onGeometryChange(for: Bool.self) { proxy in
            let frame = proxy.frame(in: .scrollView)
            return frame.minY <= 1 && frame.maxY > 1
        } action: { visible in
            if visible {
                action()
            }
        }
    }
}
