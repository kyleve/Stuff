#if DEBUG
    import SFSafeSymbols
    import SwiftUI

    struct RecordingControls: View {
        let playback: RecordingPlayback
        let firstFailure: () -> Void
        @Environment(\.reviewStyle) private var style

        var body: some View {
            VStack(spacing: style.recording.rowGap) {
                if let event = playback.current {
                    RecordingSlider(playback: playback, event: event)
                }
                HStack {
                    RecordingTransport(playback: playback)
                    if playback.recording.failure != nil {
                        Spacer(minLength: 0)
                        FirstFailureButton(action: firstFailure)
                    }
                }
            }
            .padding(.horizontal, style.recording.inset)
            .padding(.vertical, style.recording.gap)
        }
    }

    private struct RecordingSlider: View {
        @Bindable var playback: RecordingPlayback
        let event: RecordingEvent
        var body: some View {
            HStack {
                Text("Step \(event.number) of \(playback.recording.steps.count)")
                    .font(ReviewFont.callout).monospacedDigit()
                if playback.events.count > 1 {
                    Slider(
                        value: $playback.position,
                        in: 0 ... Double(playback.events.count - 1),
                        step: 1,
                    )
                    .accessibilityLabel("Recorded step")
                    .accessibilityValue(event.spoken)
                }
            }
        }
    }

    private struct RecordingTransport: View {
        let playback: RecordingPlayback
        @Environment(\.reviewStyle) private var style

        var body: some View {
            HStack(spacing: style.recording.gap) {
                RecordingStepButton(playback: playback, forward: false)
                RecordingPlayButton(playback: playback)
                RecordingStepButton(playback: playback, forward: true)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private struct RecordingStepButton: View {
        let playback: RecordingPlayback
        let forward: Bool

        var body: some View {
            Button(
                forward ? "Next" : "Previous",
                systemSymbol: forward ? .forwardEndFill : .backwardEndFill,
            ) {
                playback.move(to: playback.index + (forward ? 1 : -1))
            }
            .keyboardShortcut(forward ? .rightArrow : .leftArrow, modifiers: .option)
            .disabled(forward ? playback.atEnd : playback.index == 0)
        }
    }

    private struct RecordingPlayButton: View {
        let playback: RecordingPlayback

        var body: some View {
            Button(
                playback.playing ? "Pause" : (playback.atEnd ? "Play from start" : "Play"),
                systemSymbol: playback.playing ? .pauseFill : .playFill,
                action: playback.toggle,
            )
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.space, modifiers: [])
            .disabled(playback.events.count < 2)
        }
    }

    private struct FirstFailureButton: View {
        let action: () -> Void
        var body: some View {
            Button(action: action) {
                ViewThatFits(in: .horizontal) {
                    Text("First failure")
                    Image(systemSymbol: .exclamationmarkTriangleFill)
                }
            }
            .accessibilityLabel("First failure")
            .keyboardShortcut("f", modifiers: [.command, .option])
            .buttonStyle(.bordered)
        }
    }
#endif
