import SFSafeSymbols
import SwiftUI

struct PanelButtonStyle: ButtonStyle {
    enum Kind {
        case action
        case tile
        case selected
    }

    @Environment(\.gameStyle) private var style
    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: style.panel.radius, style: .continuous)
        let fill = switch kind {
            case .action: style.orange
            case .tile: style.panel.tile
            case .selected: style.panel.selection
        }
        let text = switch kind {
            case .action: style.ink
            case .tile: Color.white
            case .selected: style.panel.selectedText
        }
        configuration.label
            .font(style.panel.label)
            .foregroundStyle(text)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: style.minimumTap)
            .contentShape(shape)
            .background(fill, in: shape)
            .overlay(shape.inset(by: -0.8).strokeBorder(
                kind == .selected ? style.orange : style.panel.border,
                lineWidth: 0.8,
            ))
            .opacity(configuration.isPressed ? 0.67 : 1)
    }
}

struct DriveButton: View {
    @Environment(\.gameStyle) private var style
    let title: LocalizedStringResource
    let resume: () -> Void

    var body: some View {
        Button(action: resume) {
            HStack(spacing: style.panel.spacing) {
                Image(systemSymbol: .playFill).imageScale(.small)
                Text(title)
            }
        }
        .buttonStyle(PanelButtonStyle(kind: .action))
    }
}

struct Eyebrow: View {
    @Environment(\.gameStyle) private var style
    let label: LocalizedStringResource

    var body: some View {
        Text(label)
            .textCase(.uppercase).font(style.eyebrow)
            .tracking(1.4).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
    #Preview { DriveButton(title: .mapResume, resume: {}).gameRoot() }
#endif
