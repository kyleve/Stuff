import SFSafeSymbols
import SwiftUI

struct DriveToolbar: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 5 : 10) {
            ViewThatFits(in: .horizontal) {
                OpelBadge(small: compact)
                if !compact {
                    OpelBadge(small: true)
                }
                OpelBadge(small: true, includesYear: false)
                Color.clear.frame(width: 0, height: 0)
            }
            Spacer(minLength: 0)
            ConditionsPill(session: session, compact: compact)
            ToolbarAction(
                title: .controlCamera,
                value: session.instruments.camera.name,
                icon: .camera,
            ) {
                session.perform(.camera, date: .now)
            }
            if !compact {
                HeadlightsButton(session: session)
            }
            SoundButton(session: session)
            ToolbarAction(title: .controlPause, icon: .pauseFill) {
                session.perform(.map, date: .now)
            }
        }
        .buttonStyle(InstrumentStyle())
        .foregroundStyle(.white)
    }
}

private struct SoundButton: View {
    let session: DriveSession

    var body: some View {
        ToolbarAction(
            title: .controlSound,
            value: session.soundEnabled ? .controlEnabled : .controlDisabled,
            icon: session.soundEnabled ? .speakerWave2Fill : .speakerSlashFill,
        ) {
            session.perform(.sound, date: .now)
        }
    }
}

private struct HeadlightsButton: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession

    var body: some View {
        let on = session.instruments.lights
        ToolbarAction(
            title: .controlLights,
            value: on ? .controlEnabled : .controlDisabled,
            icon: on ? .headlightHighBeamFill : .headlightHighBeam,
        ) {
            session.perform(.lights, date: .now)
        }
        .foregroundStyle(on ? style.hud.highBeam : .white)
    }
}

struct ToolbarAction: View {
    let title: LocalizedStringResource
    var value: LocalizedStringResource?
    let icon: SFSymbol
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemSymbol: icon)
        }
        .accessibilityLabel(Text(title))
        .accessibilityValue(value.map(Text.init) ?? Text(verbatim: ""))
        .help(Text(title))
    }
}

struct InstrumentStyle: ButtonStyle {
    @Environment(\.gameStyle) private var style

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: style.hud.symbolSize, weight: .semibold))
            .frame(minWidth: style.minimumTap, minHeight: style.minimumTap)
            .background(configuration.isPressed ? style.orange : style.hud.glass, in: Capsule())
            .overlay(Capsule().strokeBorder(style.hud.border, lineWidth: 0.8))
            .contentShape(Capsule())
            .shadow(color: .black.opacity(0.27), radius: 3, y: 2)
    }
}

#if DEBUG
    #Preview { DriveToolbar(session: PreviewDrive.session(), compact: true).gameRoot() }
#endif
