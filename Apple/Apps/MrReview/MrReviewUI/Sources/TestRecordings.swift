#if DEBUG
    import MrReviewAPI
    import OSLog
    import SFSafeSymbols
    import SwiftUI
    import UniformTypeIdentifiers

    @Observable @MainActor
    final class RecordingViewer {
        struct Selection: Identifiable {
            let id = UUID()
            let url: URL
        }

        enum State {
            case empty
            case opening(Selection)
            case failed(any Error)
            case loaded(RecordingPlayback)
        }

        private(set) var state = State.empty

        var selection: Selection? {
            guard case let .opening(file) = state else { return nil }
            return file
        }

        func choose(_ result: Result<URL, any Error>) {
            close()
            switch result {
                case let .success(url): state = .opening(Selection(url: url))
                case let .failure(error): fail(error)
            }
        }

        func open(_ file: Selection) async {
            guard selection?.id == file.id else { return }
            do {
                let recording = try await Self.read(file.url)
                guard !Task.isCancelled, selection?.id == file.id else { return }
                state = .loaded(RecordingPlayback(recording))
            } catch {
                guard !Task.isCancelled, selection?.id == file.id else { return }
                fail(error)
            }
        }

        @concurrent private static func read(_ url: URL) async throws -> TestRecording {
            try Task.checkCancellation()
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            return try TestRecording.read(url)
        }

        func close() {
            if case let .loaded(playback) = state {
                playback.pause()
            }
            state = .empty
        }

        private func fail(_ error: any Error) {
            Logger(subsystem: "com.stuff.mrreview", category: "test-recording")
                .error("Could not open the selected test recording.")
            state = .failed(error)
        }
    }

    struct TestRecordings: View {
        @State private var viewer: RecordingViewer
        @State private var choosing = false

        init(viewer: RecordingViewer = RecordingViewer()) {
            _viewer = State(initialValue: viewer)
        }

        var body: some View {
            let file = viewer.selection
            ZStack {
                switch viewer.state {
                    case .empty: RecordingPrompt(error: nil) { choosing = true }
                    case .opening: ProgressView("Opening recording…")
                    case let .failed(error): RecordingPrompt(error: error) { choosing = true }
                    case let .loaded(playback): RecordingTimeline(
                            playback: playback,
                            close: viewer.close,
                        )
                }
            }
            .navigationTitle(SettingsPage.recordings.title)
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(
                isPresented: $choosing,
                allowedContentTypes: [.json],
                onCompletion: viewer.choose,
            )
            .task(id: file?.id) {
                if let file {
                    await viewer.open(file)
                }
            }
            .onDisappear { viewer.close() }
        }
    }

    private struct RecordingPrompt: View {
        let error: (any Error)?
        let choose: () -> Void

        private var description: String {
            guard let error else {
                return "Choose a local JSON file from a Mr Review test. Playback stays on this device and never reruns the test."
            }
            switch error {
                case TestRecording.Problem.incompatible:
                    return "Unsupported recording version or format. Choose a JSON recording from this build of Mr Review."
                case TestRecording.Problem.tooLarge:
                    return "The recording exceeds the 256 KiB limit."
                case TestRecording.Problem.incomplete, is DecodingError:
                    return "Choose a valid Mr Review JSON recording up to 256 KiB."
                default:
                    return "Check that this device can read the file and try again."
            }
        }

        var body: some View {
            ContentUnavailableView {
                Label(
                    error == nil ? "Recorded test events" : "Can’t open recording",
                    systemSymbol: error == nil ? .playRectangle : .exclamationmarkTriangle,
                )
            } description: {
                Text(verbatim: description)
            } actions: {
                Button("Open recording…", action: choose)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("o")
            }
        }
    }

    #Preview { NavigationStack { TestRecordings() }.reviewRoot() }
#endif
