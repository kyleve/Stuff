import SwiftUI

struct TrackIndicator: View {
    @Environment(\.gameStyle) private var style
    let sign: TrackSign
    let selectNext: () -> Void

    private var direction: LocalizedStringResource {
        switch sign.destination {
            case .junction(_, .left, _): .trackLeft
            case .junction(_, .right, _): .trackRight
            case .junction(_, .straight, _): .trackStraight
            case .end: .trackEnd
        }
    }

    private var street: Text {
        switch sign.destination {
            case let .junction(street, _, _): Text(verbatim: street)
            case .end: Text(sign.backing ? .trackToAdvance : .trackToReverse)
        }
    }

    private var distance: Text {
        Text(
            Measurement(value: Double(sign.metres), unit: UnitLength.meters),
            format: .measurement(
                width: .abbreviated,
                usage: .asProvided,
                numberFormatStyle: .number.precision(.fractionLength(0)),
            ),
        )
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15)
        Button(action: selectNext) {
            HStack(spacing: 6) {
                TrackDiagram(destination: sign.destination)
                    .frame(width: 30, height: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if sign.backing {
                            Text(.trackBacking)
                        }
                        Text(direction).foregroundStyle(style.orange)
                        distance.monospacedDigit()
                    }
                    .font(.caption.bold())
                    street.font(style.hud.trackStreet)
                }
                #if targetEnvironment(macCatalyst)
                    if sign.destination != .end {
                        Spacer(minLength: 0)
                        Keys(text: "X").accessibilityHidden(true)
                    }
                #endif
            }
            .textCase(.uppercase)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            // Keep the tap target in place while the street name changes.
            .frame(
                maxWidth: style.panel.stacked ? .infinity : 228,
                minHeight: style.minimumTap,
                alignment: .leading,
            )
            .background(style.hud.glass, in: shape)
            .overlay(shape.strokeBorder(style.hud.border, lineWidth: 1))
            .contentShape(shape)
            .shadow(color: .black.opacity(0.27), radius: 3, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(sign.destination == .end)
        .accessibilityHint(sign.destination == .end ? Text(verbatim: "") : Text(.trackChoose))
        .help(sign.destination == .end ? street : Text(.trackChoose))
    }
}

#if DEBUG
    #Preview {
        VStack {
            TrackIndicator(sign: .init(
                destination: .junction(
                    street: "Michelangelo Court",
                    chosen: .right,
                    arms: [.left, .right],
                ),
                metres: 26,
                backing: false,
            )) {}
            TrackIndicator(sign: .init(destination: .end, metres: 0, backing: false)) {}
        }.gameRoot()
    }
#endif
