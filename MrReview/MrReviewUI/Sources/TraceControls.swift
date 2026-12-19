import MrReviewAPI
import SwiftUI

struct TraceControls: View {
    let playback: ProtocolPlayback
    @Environment(\.scenePhase) private var scene

    var body: some View {
        if let state = playback.state {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: playback.run.name).font(ReviewFont.headline)
                LabeledContent("State", value: "\(state.number) · \(state.action)")
                if let actor = state.actor {
                    LabeledContent("Actor", value: actor)
                }
                HStack {
                    Button("Previous") { playback.move(to: playback.index - 1) }
                        .disabled(playback.index == 0)
                    Button(playback.playing ? "Pause" : (playback.atEnd ? "Replay" : "Play")) {
                        playback.toggle()
                    }
                    .buttonStyle(.borderedProminent).disabled(playback.run.steps.count < 2)
                    Button("Next") { playback.move(to: playback.index + 1) }
                        .disabled(playback.atEnd)
                }.buttonStyle(.bordered)
                if playback.run.steps.count > 1 {
                    Slider(
                        value: Binding(
                            get: { Double(playback.index) },
                            set: { playback.move(to: Int($0)) },
                        ),
                        in: 0 ... Double(playback.run.steps.count - 1),
                        step: 1,
                    )
                    .accessibilityLabel("Recorded state").accessibilityValue("\(state.number)")
                }
                if let issue = playback.issue {
                    Text(verbatim: issue)
                }
                if state.stuttering {
                    Text("Stuttering step")
                }
                if let loop = state.loopTo {
                    Text("Loop to state \(loop)")
                }
                TraceValues(playback: playback, state: state)
            }
            .task(id: playback.playing) {
                guard playback.playing else { return }
                do {
                    while playback.playing {
                        try await Task.sleep(for: .milliseconds(1300))
                        try Task.checkCancellation()
                        playback.advance()
                    }
                } catch is CancellationError { return } catch { playback.pause() }
            }
            .onDisappear { playback.pause() }
            .onChange(of: scene) {
                _, phase in if phase != .active {
                    playback.pause()
                }
            }
        }
    }
}

private struct TraceValues: View {
    let playback: ProtocolPlayback
    let state: ProtocolState
    var body: some View {
        ForEach(state.changed, id: \.self) { key in
            let before = playback.index > 0 ? playback.run.steps[playback.index - 1] : nil
            let previous = before?.number == state.number - 1 ? before?.values[key] : nil
            LabeledContent(
                key,
                value: [previous, state.values[key]].compactMap(\.self).joined(separator: " → "),
            )
        }
        DisclosureGroup("Full recorded state") {
            ForEach(state.values.keys.sorted(), id: \.self) { key in
                LabeledContent(key, value: state.values[key] ?? "")
            }
        }
    }
}
