#if DEBUG
    import Foundation
    import MrReviewAPI
    import Observation

    /// Positions in the scrubber belong to the current filter. Step numbers always
    /// refer to the original report, even when two devices' clocks go backwards.
    @Observable @MainActor
    final class RecordingPlayback {
        let recording: TestRecording
        let operations: [RecordingEvent.Operation]
        private let all: [RecordingEvent]
        private(set) var events: [RecordingEvent]
        private(set) var index = 0
        private(set) var playing = false
        private var filter: RecordingEvent.Operation?

        init(_ recording: TestRecording) {
            self.recording = recording
            let events = RecordingEvent.timeline(recording)
            all = events
            self.events = events
            var seen = Set<RecordingEvent.Operation>()
            operations = events.map(\.operation).filter { seen.insert($0).inserted }
        }

        var current: RecordingEvent? {
            events.indices.contains(index) ? events[index] : nil
        }

        var following: RecordingEvent.Operation? {
            get { filter }
            set {
                guard newValue != filter else { return }
                let step = current?.number
                playing = false
                filter = newValue
                events = newValue.map { selected in all.filter { $0.operation == selected } } ?? all
                index = events.firstIndex { $0.number == step } ?? 0
            }
        }

        var position: Double {
            get { Double(index) }
            set { move(to: Int(newValue.rounded())) }
        }

        var atEnd: Bool {
            index + 1 >= events.count
        }

        func move(to index: Int) {
            pause()
            guard events.indices.contains(index) else { return }
            self.index = index
        }

        func firstFailure() {
            guard let failure = recording.failure else { return }
            following = nil
            move(to: min(failure.step, events.count) - 1)
        }

        func toggle() {
            guard !playing else { pause(); return }
            guard events.count > 1 else { return }
            if atEnd {
                index = 0
            }
            playing = true
        }

        func pause() {
            playing = false
        }

        func advance() {
            guard playing, !atEnd else { pause(); return }
            index += 1
            if atEnd {
                pause()
            }
        }
    }
#endif
