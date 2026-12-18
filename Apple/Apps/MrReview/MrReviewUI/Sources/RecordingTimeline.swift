#if DEBUG
    import MrReviewAPI
    import SFSafeSymbols
    import SnapshotKit
    import SwiftUI

    struct RecordingTimeline: View {
        let playback: RecordingPlayback
        let close: () -> Void
        @Environment(\.scenePhase) private var scene
        @State private var missingFailure: RecordingEvent?

        var body: some View {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    RecordingHeader(playback: playback)
                    Divider()
                    RecordingList(playback: playback)
                    Divider()
                    RecordingControls(playback: playback) {
                        revealFailure(using: proxy)
                    }
                }
                .onChange(of: playback.current?.number) { previous, step in
                    guard let step else { return }
                    // Re-centering adjacent self-sizing rows while their counts expand
                    // can push the selected row offscreen on Mac Catalyst.
                    let adjacent = previous.map { abs($0 - step) == 1 } ?? false
                    proxy.scrollTo(step, anchor: adjacent ? nil : .center)
                }
            }
            .alert(item: $missingFailure) { summary in
                Alert(
                    title: Text("First failure at step \(summary.number)"),
                    message: Text(
                        "The recording reached its limit after step \(playback.recording.steps.count). Only the failure summary was saved.\n\n\(summary.spoken)",
                    ),
                )
            }
            .toolbar {
                Button("Close recording", systemSymbol: .xmarkCircle, action: close)
                    .keyboardShortcut("w", modifiers: [.command, .shift])
            }
            .task(id: playback.playing) {
                while playback.playing {
                    do { try await Task.sleep(for: .milliseconds(1300)) }
                    catch { return }
                    guard !Task.isCancelled else { return }
                    playback.advance()
                }
            }
            .onChange(of: scene) { _, phase in
                if phase != .active {
                    playback.pause()
                }
            }
            .onDisappear { playback.pause() }
        }

        private func revealFailure(using proxy: ScrollViewProxy) {
            guard let failure = playback.recording.failure else { return }
            let previous = playback.current?.number
            playback.firstFailure()
            missingFailure = RecordingEvent.missingFailure(failure)
            guard missingFailure == nil, let current = playback.current else { return }
            if previous == current.number {
                proxy.scrollTo(current.number, anchor: .center)
            }
            AccessibilityNotification.Announcement(current.spoken).post()
        }
    }

    private struct RecordingHeader: View {
        let playback: RecordingPlayback
        @Environment(\.reviewStyle) private var style

        var body: some View {
            let recording = playback.recording
            VStack(alignment: .leading, spacing: style.recording.rowGap) {
                Text(recording.scenario.title).font(ReviewFont.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        RecordingCaption(recording: recording)
                        Spacer()
                        RecordingFilter(playback: playback)
                    }
                    VStack(alignment: .leading) {
                        RecordingCaption(recording: recording)
                        RecordingFilter(playback: playback)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, style.recording.inset)
            .padding(.vertical, style.recording.gap)
        }
    }

    private struct RecordingCaption: View {
        let recording: TestRecording
        var body: some View {
            Text(recording.truncated ? "Recorded test · Partial" : "Recorded test")
                .font(ReviewFont.callout).foregroundStyle(.secondary)
        }
    }

    private struct RecordingFilter: View {
        @Bindable var playback: RecordingPlayback
        var body: some View {
            Picker("Follow operation", selection: $playback.following) {
                Text("All operations").tag(RecordingEvent.Operation?.none)
                ForEach(playback.operations, id: \.self) { operation in
                    Text(operation.title).tag(Optional(operation))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private struct RecordingList: View {
        let playback: RecordingPlayback

        var body: some View {
            List {
                ForEach(playback.events.enumerated(), id: \.element.id) { index, event in
                    RecordingRow(event: event, selected: index == playback.index) {
                        playback.move(to: index)
                    }
                }
                if playback.recording.truncated {
                    RecordingGap(recording: playback.recording)
                }
            }
            .listStyle(.plain)
        }
    }

    private struct RecordingGap: View {
        let recording: TestRecording
        var body: some View {
            VStack(alignment: .leading) {
                Label("Recording limit reached", systemSymbol: .exclamationmarkTriangle)
                    .font(ReviewFont.headline)
                Text(
                    "Playback stops at step \(recording.steps.count). Later steps weren’t captured.",
                )
                if let failure = recording.failure,
                   let summary = RecordingEvent.missingFailure(failure)
                {
                    Text("Saved summary").font(ReviewFont.headline)
                    Text(summary.spoken)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    enum RecordingSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            // The wide timeline splits devices into lanes. Large text puts them back in sequence.
            SnapshotCase(name: "FirstFailure", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ) + SnapshotConfiguration.combinations(
                devices: [.iPadFullContent],
                layoutTraits: [.tabletPortrait],
            ) + SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                colorSchemes: [.dark],
                dynamicTypes: [.accessibility3],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                NavigationStack {
                    RecordingTimeline(playback: failedPlayback(), close: {})
                        .navigationTitle(SettingsPage.recordings.title)
                        .navigationBarTitleDisplayMode(.inline)
                }.font(.body).reviewRoot()
            }
        }

        @MainActor private static func failedPlayback() -> RecordingPlayback {
            let playback = RecordingPlayback(duplicate)
            playback.firstFailure()
            return playback
        }

        static var duplicate: TestRecording {
            func event(
                _ device: TestRecording.Device,
                _ kind: TestRecording.Step.Kind,
            ) -> TestRecording.Step {
                .init(
                    device: device,
                    operation: .comment,
                    tick: 0,
                    kind: kind,
                    alias: .init(operation: 1, draft: 1, version: 1),
                )
            }
            return TestRecording(scenario: .duplicate, steps: [
                event(.mini, .event(.attempt)),
                event(.mini, .check(.saved, actual: 1, expected: 1)),
                event(.phone, .event(.dropped)),
                event(.mac, .check(.visible, actual: 1, expected: 1)),
                event(.mini, .event(.attempt)),
                event(.mac, .check(.visible, actual: 2, expected: 1)),
                event(.mac, .check(.visible, actual: 1, expected: 1)),
            ], failure: .init(reason: .check, step: 6), truncated: false, control: true)
        }
    }

    #Preview { RecordingSnapshots.snapshotPreviews }
#endif
