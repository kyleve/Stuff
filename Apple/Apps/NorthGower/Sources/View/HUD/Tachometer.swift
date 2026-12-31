import SFSafeSymbols
import SwiftUI

struct Tachometer: View {
    @Environment(\.gameStyle) private var style
    let instruments: Instruments
    let diameter: CGFloat

    private var gear: String {
        switch instruments.gear {
            case -1: String(localized: .gameGearReverse)
            case 0: String(localized: .gameGearNeutral)
            default:
                switch instruments.vehicle.family {
                    case .opel: instruments.gear.formatted()
                    case .r68, .gvb15g, .muni, .powell: String(localized: .gameGearForward)
                }
        }
    }

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: size.width / 2, y: size.height / 2)
            drawScale(in: &context)
        }
        .overlay { Speed(instruments: instruments, gear: gear, size: diameter) }
        .frame(width: diameter, height: diameter)
        .background(style.hud.glass, in: Circle())
        .shadow(color: .black.opacity(0.4), radius: 5, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(.controlGauge))
        .accessibilityValue(Text(verbatim: reading))
    }

    private var reading: String {
        let speed = Measurement(value: Double(instruments.speed), unit: UnitSpeed.kilometersPerHour)
        let formatted = speed.formatted(.measurement(width: .wide, usage: .asProvided))
        return "\(formatted), \(String(localized: .controlGear)) \(gear)"
    }

    private func drawScale(in context: inout GraphicsContext) {
        func angle(_ mark: Double) -> Double {
            .pi * (0.748 + 0.188 * mark)
        }
        func point(_ mark: Double, _ radius: Double) -> CGPoint {
            CGPoint(x: cos(angle(mark)) * radius, y: sin(angle(mark)) * radius)
        }
        func arc(_ from: Double, _ to: Double) -> Path {
            var path = Path()
            path.addArc(
                center: .zero,
                radius: 0.96,
                startAngle: .radians(angle(from)),
                endAngle: .radians(angle(to)),
                clockwise: false,
            )
            return path
        }
        let reading: Double
        let labelStep, increment: Int
        switch instruments.vehicle.family {
            case .opel:
                reading = Double(instruments.rpm) / 1000
                labelStep = 5
                increment = 1
            case .r68, .gvb15g, .muni:
                reading = Double(instruments.speed) / 12.5
                labelStep = 10
                increment = 25
            case .powell:
                reading = Double(instruments.speed) / 2.5
                labelStep = 10
                increment = 5
        }
        context.stroke(arc(0, 6), with: .color(style.gauge.arc.opacity(0.41)), lineWidth: 0.017)
        context.stroke(arc(6, 8), with: .color(style.gauge.warning), lineWidth: 0.024)
        context.stroke(arc(0, reading), with: .color(style.orange), lineWidth: 0.047)
        for notch in 0 ... 40 {
            let mark = Double(notch) / 5
            let bold = notch.isMultiple(of: 5)
            let color = notch >= 30 ? style.gauge.warning : style.gauge.arc
            var tick = Path()
            tick.move(to: point(mark, bold ? 0.77 : 0.83))
            tick.addLine(to: point(mark, 0.895))
            context.stroke(tick, with: .color(color), lineWidth: bold ? 0.021 : 0.011)
            if notch.isMultiple(of: labelStep) {
                var label = context
                let anchor = point(mark, 0.665)
                label.translateBy(x: anchor.x, y: anchor.y)
                label.scaleBy(x: 0.01, y: 0.01)
                let value = notch / labelStep * increment
                let digit = Text(value, format: .number).font(.system(size: 12, weight: .bold))
                    .foregroundStyle(color)
                label.draw(digit, at: .zero)
            }
        }

        var needle = Path()
        needle.move(to: point(reading, 0.505))
        needle.addLine(to: point(reading - 0.073, 0.995))
        needle.addLine(to: point(reading + 0.073, 0.995))
        needle.closeSubpath()
        context.fill(needle, with: .color(style.orange))
    }
}

private struct Speed: View {
    @Environment(\.gameStyle) private var style
    let instruments: Instruments
    let gear: String
    let size: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Image(systemSymbol: .headlightHighBeamFill)
                .font(.system(size: size * 0.079)).foregroundStyle(style.hud.highBeam)
                .opacity(instruments.lights ? 1 : 0)
            Text(instruments.speed, format: .number)
                .font(.system(size: size * 0.305, weight: .black).width(.compressed).italic()
                    .monospacedDigit())
            Text(.gameSpeedUnit).textCase(.uppercase)
                .font(.system(size: size * 0.066, weight: .bold)).tracking(size * 0.008)
            Text(verbatim: gear)
                .font(.system(size: size * 0.105, weight: .heavy).width(.condensed).italic())
                .frame(width: size * 0.14, height: size * 0.131)
                .background(style.orange, in: RoundedRectangle(cornerRadius: size * 0.026))
                .foregroundStyle(style.ink).padding(.top, size * 0.057)
        }
        .foregroundStyle(.white)
        .offset(y: size * 0.083)
    }
}

#if DEBUG
    #Preview {
        Tachometer(instruments: PreviewDrive.session().instruments, diameter: 192).gameRoot()
    }
#endif
