import SFSafeSymbols
import SwiftUI

struct DriveToolbar: View {
    let session: DriveSession
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? 5 : 10) {
            let vehicle = session.instruments.vehicle
            VehicleButton(vehicle: vehicle, compact: compact) {
                session.perform(.garage, date: .now)
            }
            Spacer(minLength: 0)
            ConditionsPill(session: session, compact: compact)
            ToolbarAction(
                title: .controlCamera,
                value: session.instruments.camera.name(for: vehicle),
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

private struct VehicleButton: View {
    @Environment(\.gameStyle) private var style
    let vehicle: Vehicle
    let compact: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            ViewThatFits(in: .horizontal) {
                if !compact {
                    VehicleBadge(vehicle: vehicle, layout: .standard)
                }
                VehicleBadge(vehicle: vehicle, layout: .compact)
                VehicleBadge(vehicle: vehicle, layout: .model)
                VehicleBadge(vehicle: vehicle, layout: .emblem)
            }
            .frame(minWidth: style.minimumTap, minHeight: style.minimumTap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.garageChange))
        .accessibilityValue(Text(vehicle.labels.accessibleName))
        .help(Text(.garageChange))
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

    var highlighted = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: style.hud.symbolSize, weight: .semibold))
            .frame(minWidth: style.minimumTap, minHeight: style.minimumTap)
            .background(
                highlighted || configuration.isPressed ? style.orange : style.hud.glass,
                in: Capsule(),
            )
            .overlay(Capsule().strokeBorder(style.hud.border, lineWidth: 0.8))
            .contentShape(Capsule())
            .shadow(color: .black.opacity(0.27), radius: 3, y: 2)
    }
}

#if DEBUG
    #Preview { DriveToolbar(session: PreviewDrive.session(), compact: true).gameRoot() }
#endif
