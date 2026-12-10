import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFeed: View {
    @Bindable var reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data
    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewColumns) private var columns
    @State private var reflowAnchor: PullPosition?
    @State private var wide = false
    private struct JumpLayout: Equatable {
        let id: UUID
        let size: CGSize
        let leading: PullPosition?
    }

    @State private var laidOutSize: CGSize = .zero
    @State private var jump: Task<Void, Never>?

    private var movement: ReviewMovement {
        func action(_ direction: Int) -> (@MainActor () -> Void)? {
            guard reader.canStep(direction) else { return nil }
            return {
                jump?.cancel()
                jump = Task { await reader.step(direction, patch: patch) }
            }
        }
        return ReviewMovement(previous: action(-1), next: action(1))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    PullHeader(reader: reader).id(PullPosition(file: ""))
                        .readingPosition(.init(file: ""), reader: reader)
                    ForEach(reader.entries) { entry in
                        VStack(alignment: .leading, spacing: 0) {
                            section(entry)
                        }
                        .id(entry.id)
                        .readingPosition(entry.id, reader: reader)
                    }
                }
                .scrollTargetLayout()
            }
            // Let the scroll view keep its leading row through text reflow.
            // Its estimate can lag on long jumps. Geometry reports the actual
            // reading position to links, shortcuts and bookmarks.
            .scrollPosition(id: $reflowAnchor, anchor: .top)
            .modifier(ReadingScroll())
            .modifier(ReadingKeys(navigation: reader.navigationID))
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    jump?.cancel()
                    reader.leaveLinkedPosition()
                }
            }
            .onScrollGeometryChange(for: CGSize.self) {
                $0.containerSize.height > 0 ? $0.contentSize : .zero
            } action: { _, size in laidOutSize = size }
            .task(id: reader.scroll.map { JumpLayout(
                id: $0.id,
                size: laidOutSize,
                leading: reader.top,
            ) }) {
                guard laidOutSize.height > 0, !Task.isCancelled,
                      let request = reader.scroll else { return }
                // A distant lazy-stack estimate can leave the requested line just
                // above the viewport, even after retrying at the same top edge.
                // On a retry, leave room for the estimate to move either way.
                if request.position.line != nil, reader.retrying(request) {
                    proxy.scrollTo(request.position, anchor: .center)
                } else {
                    reflowAnchor = request.position
                    proxy.scrollTo(request.position, anchor: .top)
                }
                reader.scrolled(request)
            }
        }
        .onGeometryChange(for: Bool.self) { [threshold = style.diff.minimumSplitWidth] in
            $0.size.width >= threshold
        } action: { value in
            wide = value
            reader.setSplit(value && reader.splitPreferred)
        }
        // A cached patch can scroll its header off screen before the rules
        // arrive. Keep a waiter for the visible file outside the lazy stack.
        .task(id: reader.visibleRuleFile) {
            if let file = reader.visibleRuleFile {
                await reader.readRules(file)
            }
        }
        .task(id: reader.nextPatch, priority: .utility) {
            if let next = reader.nextPatch {
                // Share the device cache with other windows. Keep speculative
                // content and any transient failure out of this reader.
                _ = try? await patch(next, 3)
            }
        }
        .onAppear {
            if let columns {
                reader.splitPreferred = columns.splitPreferred
            }
        }
        .onChange(of: reader.splitPreferred) { _, enabled in
            columns?.splitPreferred = enabled
            reader.setSplit(wide && enabled)
        }
        .safeAreaInset(edge: .top, spacing: 0) { strip }
        .environment(\.changeMovement, movement)
        .environment(\.threadCommands, ThreadCommands.pull(reader))
        .focusedSceneValue(\.reviewThreads, ThreadCommands.pull(reader))
        .onDisappear { jump?.cancel() }
        .onChange(of: reader.code?.presented) { _, _ in jump?.cancel() }
        .onChange(of: reader.code?.path) { _, _ in jump?.cancel() }
        .toolbar { PullToolbar(reader: reader, wide: wide) }
        .modifier(ReviewNavigator(
            title: "Files",
            prompt: "Find a changed file",
        ) { query, select in
            PullFileList(reader: reader, query: query, select: select)
        })
        .modifier(CodePanel(reader: reader))
        .sheet(item: $reader.explaining) { PullRuleExplanation(reader: reader, target: $0) }
        .sheet(isPresented: $reader.previewing) { PullRulePreviewView(reader: reader) }
        .alert(
            "File override",
            isPresented: Binding(
                get: { reader.overrideFailure != nil },
                set: {
                    if !$0 {
                        reader.overrideFailure = nil
                    }
                },
            ),
        ) {
            Button("OK") { reader.overrideFailure = nil }
        } message: { Text(reader.overrideFailure ?? "") }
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
            if let code = reader.code {
                if let start = code.rangeStart {
                    Button("Range starts at \(start.label) · Cancel") { code.rangeStart = nil }
                }
                if let issue = code.issue ?? code.state?.issue {
                    Button("Discussion needs attention · \(issue)") { code.open() }.lineLimit(2)
                        .font(.caption)
                }
            }
            if let failure = reader.moveFailure {
                Text(failure).font(.caption)
            } else if let warning = reader.warning {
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
                detail: reader.changeLabel,
                ticks: reader.changeTicks,
                jump: { file, fraction in
                    jump?.cancel()
                    jump = Task { await reader.jump(file, fraction: fraction, patch: patch) }
                },
            )
        }
        .background(.background)
    }

    @ViewBuilder private func section(_ entry: PullReader.Entry) -> some View {
        let file = entry.file
        switch entry.kind {
            case .header:
                PullFileHeader(reader: reader, file: file)
            case .checking:
                ProgressView("Checking review rules")
                    .padding()
                    .task { await reader.readRules(file.id) }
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
                if row.omission != nil {
                    PullGap(reader: reader, row: row)
                }
                if row.omitted == 0 {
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
            if let code = reader.code {
                Button("Code discussion", systemSymbol: .bubbleLeft) { code.presented.toggle() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
            }
            Menu {
                if wide {
                    Toggle("Side by side", isOn: $reader.splitPreferred)
                }
                ReadingSizeMenu()
                Button("Review focus") { reader.focusOpen = true }
                Button(reader.only ? "Show full diff" : "Focus only", action: reader.toggleFocus)
                    .disabled(!reader.only && !reader.review.focus
                        .contains { $0.fileID != nil && $0.issue == nil })
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                if reader.rules == nil {
                    Button(
                        reader.showEverything ? "Restore folds" : "Show everything",
                        action: reader.toggleEverything,
                    )
                } else {
                    Section("Base rules · \(reader.review.diff.base.prefix(8))") {
                        Button(
                            reader.showEverything ? "Restore folds" : "Show everything",
                            action: reader.toggleEverything,
                        )
                        Button(
                            reader.usingRules ? "Turn rules off" : "Turn rules on",
                            action: reader.toggleRules,
                        )
                        Button("Preview head rules") { reader.previewing = true }
                    }
                }
                ShareLink("Share this comparison", item: reader.destination().url)
                Link("Open on GitHub", destination: reader.review.metadata.summary.id.url)
            } label: { Label("Review options", systemSymbol: .ellipsisCircle) }
        }
    }
}

extension View {
    /// Track geometry on the lazy rows themselves. Scroll-target callbacks
    /// can miss a distant jump while SwiftUI estimates intervening heights.
    fileprivate func readingPosition(_ id: PullPosition, reader: PullReader) -> some View {
        onGeometryChange(for: PullReader.Visibility.self) { proxy in
            guard let viewport = proxy.bounds(of: .scrollView) else { return .outside }
            let frame = CGRect(origin: .zero, size: proxy.size)
            guard frame.intersects(viewport) else { return .outside }
            return frame.minY <= viewport.minY + 1 && frame.maxY > viewport
                .minY + 1 ? .leading : .visible
        } action: { visibility in
            reader.visibility(visibility, of: id)
        }
        .onDisappear { reader.visibility(.outside, of: id) }
    }
}
