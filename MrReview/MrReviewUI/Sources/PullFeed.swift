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

/// Only the strip and keyboard commands need the exact reading position
/// between jumps. The document observes it while correcting a pending jump.
struct PullReadingControls: ViewModifier {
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
            .environment(\.cancelPullMovement) { jump?.cancel() }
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
                        .font(ReviewFont.caption)
                }
            }
            if let failure = reader.moveFailure {
                Text(failure).font(ReviewFont.caption)
            } else if reader.missedPosition {
                Text("Couldn’t reach that position. Open the file or link again.")
                    .font(ReviewFont.caption)
            } else if let warning = reader.warning {
                Text(warning).font(ReviewFont.caption)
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
                displayPath: { index in
                    let file = reader.sections[index].file
                    return reader.historyFiles[file.id] == nil ? nil : reader.displayPath(file)
                },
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

extension EnvironmentValues {
    @Entry var cancelPullMovement: (@MainActor () -> Void)?
}
