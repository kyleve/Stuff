import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFeed: View {
    @Bindable var reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data
    @Environment(\.reviewStyle) private var style
    @Environment(\.reviewColumns) private var columns
    @State private var wide = false

    var body: some View {
        let commands = ThreadCommands.pull(reader)
        return PullDocument(reader: reader, patch: patch, image: image)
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
            .environment(\.threadCommands, commands)
            .focusedSceneValue(\.reviewThreads, commands)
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
}

/// Keep scroll state and patch layout inside the document. Moving between
/// lines should not rebuild the file navigator, inspector or toolbar.
private struct PullDocument: View {
    let reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data
    @State private var position = ScrollPosition(idType: PullPosition.self)
    private struct JumpLayout: Equatable {
        let id: UUID
        let size: CGSize
        let leading: PullPosition?
    }

    @State private var viewportSize: CGSize = .zero

    var body: some View {
        let pending = reader.jumpPatch
        let request = pending == nil ? reader.scroll : nil
        return ScrollView {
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
            }.scrollTargetLayout()
        }
        .scrollPosition($position, anchor: .top)
        .onChange(of: position.isPositionedByUser) { _, byUser in
            if byUser {
                reader.userPositionedViewport()
            }
        }
        .modifier(ReadingScroll())
        .modifier(ReadingKeys(navigation: reader.navigationID))
        .modifier(PullReadingControls(reader: reader, patch: patch))
        // The lazy stack refines its estimated document height even after the
        // requested row is visible. Publishing each estimate can keep Catalyst
        // laying out the reader for seconds without handling another event.
        // Only a change to the viewport itself matters for positioning.
        .onScrollGeometryChange(for: CGSize.self) {
            $0.containerSize
        } action: { _, size in viewportSize = size }
        // A jump into an unloaded file used to scroll to a short placeholder.
        // Its replacement and neighboring patches could move the destination
        // again on every layout pass. Give SwiftUI the real rows before jumping.
        .overlay(alignment: .top) {
            if let pending, let index = reader.indices[pending.file] {
                OpeningPatch(path: reader.review.diff.files[index].path) {
                    reader.leaveLinkedPosition()
                }
            }
        }
        .task(id: pending) {
            if let file = pending?.file, reader.jumpPatch == pending {
                await reader.load(file) { try await patch(file, $0) }
            }
        }
        .task(id: request.map { JumpLayout(
            id: $0.id,
            size: viewportSize,
            leading: reader.top,
        ) }) {
            guard viewportSize.height > 0, !Task.isCancelled, let request,
                  let alignment = reader.nextAlignment(for: request) else { return }
            position.scrollTo(id: request.position, anchor: alignment == .top ? .top : .center)
            reader.scrolled(request)
        }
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
                VisiblePatch(reader: reader, file: file, patch: patch)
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

/// Only the strip and keyboard commands need the exact reading position
/// between jumps. The document observes it while correcting a pending jump.
private struct PullReadingControls: ViewModifier {
    let reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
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

    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    jump?.cancel()
                    reader.leaveLinkedPosition()
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { strip }
            .environment(\.changeMovement, movement)
            .onDisappear { jump?.cancel() }
            .onChange(of: reader.code?.presented) { _, _ in jump?.cancel() }
            .onChange(of: reader.code?.path) { _, _ in jump?.cancel() }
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
            } else if reader.missedPosition {
                Text("Couldn’t reach that position. Open the file or link again.").font(.caption)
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
            reader.recordVisibility(visibility, of: id)
        }
        .onDisappear { reader.recordVisibility(.outside, of: id) }
    }
}

private struct OpeningPatch: View {
    let path: String
    let cancel: () -> Void

    var body: some View {
        Button(action: cancel) {
            HStack {
                ProgressView().controlSize(.small)
                Text("Opening " + path).lineLimit(1).truncationMode(.middle)
                Text("Cancel")
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .background(.regularMaterial, in: Capsule())
        .padding()
    }
}

/// Lazy stacks mount rows above the viewport to estimate their heights. Loading
/// those patches inserts lines above the destination, which can expose another
/// placeholder and walk the reader backwards through the whole review.
private struct VisiblePatch: View {
    let reader: PullReader
    let file: PullFile
    let patch: @MainActor (String, Int) async throws -> PullPatch
    @State private var visible = false

    var body: some View {
        let needed = visible && reader.scroll == nil && reader.jumpPatch?.file != file.id
        PullPatchStatus(reader: reader, file: file)
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView) else { return false }
                return CGRect(origin: .zero, size: proxy.size).intersects(viewport)
            } action: { visible = $0 }
            .task(id: needed ? PullReader.PatchRequest(
                file: file.id,
                request: reader.requests[file.id],
            ) : nil) {
                guard needed else { return }
                await reader.load(file.id) { try await patch(file.id, $0) }
            }
    }
}
