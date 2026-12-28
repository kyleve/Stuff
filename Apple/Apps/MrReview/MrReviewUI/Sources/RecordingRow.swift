#if DEBUG
    import MrReviewAPI
    import SFSafeSymbols
    import SwiftUI

    struct RecordingRow: View {
        let event: RecordingEvent
        let selected: Bool
        let select: () -> Void
        @Environment(\.reviewStyle) private var style

        var body: some View {
            Button(action: select) {
                HStack(alignment: .firstTextBaseline, spacing: style.recording.gap) {
                    RecordingNumber(event: event, selected: selected)
                    RecordingLanes(event: event, selected: selected)
                }
                .frame(
                    maxWidth: .infinity,
                    minHeight: style.recording.minimumTarget,
                    alignment: .leading,
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(background)
            .accessibilityLabel(event.spoken)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }

        private var background: Color {
            if event.firstFailure {
                return style.recording.failure
            }
            return selected ? style.recording.selected : .clear
        }
    }

    private struct RecordingNumber: View {
        let event: RecordingEvent
        let selected: Bool
        @Environment(\.reviewStyle) private var style

        var body: some View {
            HStack(spacing: style.recording.rowGap) {
                if selected {
                    Image(systemSymbol: .arrowtriangleRightFill)
                }
                Text(event.number, format: .number).monospacedDigit()
            }
            .font(ReviewFont.callout.weight(.semibold))
            .foregroundStyle(selected ? Color.accentColor : .secondary)
            .frame(minWidth: style.recording.stepWidth, alignment: .trailing)
        }
    }

    private struct RecordingLanes: View {
        let event: RecordingEvent
        let selected: Bool
        @Environment(\.reviewStyle) private var style

        var body: some View {
            ViewThatFits(in: .horizontal) {
                if style.recording.wideLayout, event.step.device != .github {
                    HStack(spacing: style.recording.gap) {
                        ForEach([TestRecording.Device.phone, .mini, .mac], id: \.self) { device in
                            RecordingLane(device: device, event: event, selected: selected)
                        }
                    }
                }
                RecordingLabel(event: event, selected: selected)
            }
        }
    }

    private struct RecordingLane: View {
        let device: TestRecording.Device
        let event: RecordingEvent
        let selected: Bool
        @Environment(\.reviewStyle) private var style

        var body: some View {
            if event.step.device == device {
                RecordingLabel(event: event, selected: selected)
                    .frame(
                        minWidth: style.recording.minimumLane,
                        maxWidth: .infinity,
                        alignment: .leading,
                    )
            } else {
                Spacer(minLength: style.recording.minimumLane)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private struct RecordingLabel: View {
        let event: RecordingEvent
        let selected: Bool
        @Environment(\.reviewStyle) private var style

        var body: some View {
            VStack(alignment: .leading, spacing: style.recording.rowGap) {
                if event.firstFailure {
                    Label("First failure", systemSymbol: .exclamationmarkTriangleFill)
                        .font(ReviewFont.headline)
                        .foregroundStyle(style.recording.failureInk)
                }
                Label(event.step.device.name, systemSymbol: event.step.device.symbol)
                    .font(ReviewFont.headline)
                    .labelStyle(.titleAndIcon)
                Text(event.change)
                Text(event.metadata).font(ReviewFont.callout).foregroundStyle(.secondary)
                if selected, !event.counts.isEmpty {
                    Text(event.counts).font(ReviewFont.headline)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    extension TestRecording.Device {
        fileprivate var symbol: SFSymbol {
            switch self {
                case .phone: .iphone
                case .mini: .macmini
                case .mac: .laptopcomputer
                case .github: .network
            }
        }
    }
#endif
