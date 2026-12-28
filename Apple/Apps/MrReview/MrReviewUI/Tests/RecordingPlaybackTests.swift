import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct RecordingPlaybackTests {
    @Test func firstFailureSurvivesRecoveryAndScrubbingStopsPlayback() throws {
        let playback = RecordingPlayback(RecordingSnapshots.duplicate)
        playback.toggle()
        playback.advance()
        #expect(playback.current?.number == 2)
        playback.position = 6
        #expect(!playback.playing)
        #expect(playback.current?.change == "Visible 2 → 1 · expected 1")
        playback.firstFailure()
        let failure = try #require(playback.current)
        #expect(failure.number == 6)
        #expect(failure.firstFailure)
        #expect(failure.change == "Visible 1 → 2 · expected 1")
        #expect(failure.counts == "2 attempts · 1 saved · 2 visible on MacBook")
        playback.toggle()
        playback.advance()
        #expect(!playback.playing)
        #expect(playback.current?.number == 7)
        playback.toggle()
        #expect(playback.current?.number == 1)
        playback.pause()
        playback.advance()
        #expect(playback.current?.number == 1)
    }

    @Test func followOneOperationWithoutCombiningSameDraftAttemptsOrSortingClocks() throws {
        func attempt(_ device: TestRecording.Device, tick: Int, number: Int) -> TestRecording.Step {
            .init(
                device: device,
                operation: .comment,
                tick: tick,
                kind: .event(.attempt),
                alias: .init(operation: number, draft: 1, version: 2),
            )
        }
        let playback = RecordingPlayback(TestRecording(
            scenario: .interleaved,
            steps: [
                attempt(.phone, tick: 5000, number: 1),
                attempt(.mini, tick: 0, number: 2),
                attempt(.mini, tick: 12, number: 1),
                .init(device: .mac, operation: .other, tick: 0, kind: .issue(.assertion, nil)),
            ],
            failure: .init(reason: .assertion, step: 4),
            truncated: false,
            control: false,
        ))
        let first = try #require(playback.operations.first)
        playback.following = first
        #expect(playback.events.map(\.number) == [1, 3])
        playback.toggle()
        playback.advance()
        #expect(playback.current?.counts == "2 attempts")
        #expect(playback.current?.metadata == "Comment #1 · Draft 1 v2 · 12 ms")
        #expect(!playback.playing)
        playback.firstFailure()
        #expect(playback.following == nil)
        #expect(playback.current?.number == 4)
    }

    @Test func aMissingFailureIsOnlyASummaryAndNeverAPlayableStep() throws {
        let limit = TestRecording.maximumSteps
        let step = TestRecording.Step(
            device: .mini,
            operation: .other,
            tick: 0,
            kind: .event(.ready),
        )
        let failure = TestRecording.Failure(
            reason: .check,
            step: limit + 1,
            detail: .init(
                device: .mac,
                operation: .comment,
                tick: 0,
                kind: .check(.visible, actual: 2, expected: 1),
            ),
        )
        let recording = TestRecording(
            scenario: .duplicate,
            steps: Array(repeating: step, count: limit),
            failure: failure,
            truncated: true,
            control: true,
        )
        let playback = try RecordingPlayback(TestRecording.decode(recording.encoded()))
        playback.position = Double(limit - 2)
        playback.toggle()
        playback.advance()
        #expect(!playback.playing)
        playback.firstFailure()
        #expect(playback.current?.number == limit)
        #expect(playback.current?.firstFailure == false)
        let summary = try #require(RecordingEvent.missingFailure(failure))
        #expect(summary.number == limit + 1)
        #expect(summary.change == "Visible 2 · expected 1")
        #expect(summary.counts.isEmpty)
    }

    @Test func fileReplacementAndClosingReleaseThePreviousPlayback() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try RecordingSnapshots.duplicate.encoded().write(to: url)
        let viewer = RecordingViewer()
        viewer.choose(.success(url))
        let previous = try #require(viewer.selection)
        viewer.close()
        viewer.choose(.success(url))
        let file = try #require(viewer.selection)
        await viewer.open(previous)
        #expect(viewer.selection?.id == file.id)
        await viewer.open(file)
        weak var loaded: RecordingPlayback?
        if case let .loaded(playback) = viewer.state {
            loaded = playback
            playback.firstFailure()
            playback.toggle()
        } else {
            Issue.record("Could not load the recording")
        }
        #expect(loaded?.playing == true)
        viewer.close()
        #expect(loaded == nil)

        let timeout = TestRecording(scenario: .control, steps: [
            .init(
                device: .mini,
                operation: .other,
                tick: 0,
                kind: .issue(.thrown, .init(line: 4, column: 8)),
            ),
        ], failure: .init(reason: .thrown, step: 1), truncated: false, control: true)
        try timeout.encoded().write(to: url)
        viewer.choose(.success(url))
        try await viewer.open(#require(viewer.selection))
        try FileManager.default.removeItem(at: url)
        guard case let .loaded(playback) = viewer.state else {
            Issue.record("No setup failure")
            return
        }
        playback.toggle()
        #expect(!playback.playing)
        #expect(playback.current?.number == 1)
        #expect(playback.current?.change == "Test threw an error at line 4, column 8")
    }

    @Test func invalidFilesNeverReachPlayback() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let source = try RecordingSnapshots.duplicate.encoded()
        let wrongVersion = String(decoding: source, as: UTF8.self)
            .replacingOccurrences(of: #""format":2"#, with: #""format":99"#)
        let viewer = RecordingViewer()
        for data in [
            Data("{}".utf8),
            Data(wrongVersion.utf8),
            Data(count: TestRecording.maximumBytes + 1),
        ] {
            try data.write(to: url)
            viewer.choose(.success(url))
            try await viewer.open(#require(viewer.selection))
            try FileManager.default.removeItem(at: url)
            guard case .failed = viewer.state else {
                Issue.record("Unexpectedly opened invalid file")
                continue
            }
        }
    }

    @Test func accessibilityControlsReachFirstFailureAndReturnToRecovery() async throws {
        let viewer = RecordingViewer()
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try RecordingSnapshots.duplicate.encoded().write(to: url)
        let host = UIHostingController(rootView: NavigationStack {
            TestRecordings(viewer: viewer)
        }.reviewRoot())
        try await show(host) { _ in
            let view = try #require(host.view)
            viewer.choose(.success(url))
            try await waitForHostedState("Open local file", in: view) {
                if case .loaded = viewer.state {
                    return true
                }
                return false
            }
            try FileManager.default.removeItem(at: url)
            guard case let .loaded(playback) = viewer.state else {
                Issue.record("Missing playback")
                return
            }
            try await activateHostedButton("First failure", in: view) { $0 == "First failure" }
            try await waitForHostedState("Read failure evidence", in: view) {
                playback.current?.number == 6 && hostedAccessibilityObjects(in: view).contains {
                    $0.accessibilityLabel?
                        .contains("2 attempts · 1 saved · 2 visible on MacBook") == true &&
                        $0.accessibilityTraits.contains(.selected)
                }
            }
            try await activateHostedButton("Next", in: view) { $0 == "Next" }
            try await waitForHostedState("Step to the repaired value", in: view) {
                playback.current?.number == 7
            }
            try await activateHostedButton("Previous", in: view) { $0 == "Previous" }
            try await waitForHostedState("Return to the failure", in: view) {
                playback.current?.number == 6
            }
            try await activateHostedButton("Close recording", in: view) { $0 == "Close recording" }
            try await waitForHostedState("Choose another file", in: view) {
                hostedAccessibilityObjects(in: view)
                    .contains { $0.accessibilityLabel == "Open recording…" }
            }
        }
    }
}
