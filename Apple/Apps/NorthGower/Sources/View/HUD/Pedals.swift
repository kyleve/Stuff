import SFSafeSymbols
import SwiftUI
import UIKit

struct Pedals: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let width: CGFloat

    var body: some View {
        // At the narrowest display zoom, six enlarged targets can exceed
        // the safe width. Keep the standard minimum for every control.
        let size = max(GameStyle.default.minimumTap, min(72, (width - 30) / 6))
        let round = min(size, max(style.minimumTap, size * 0.82))
        HStack(spacing: min(12, max(4, (width - 6 * size) / 7))) {
            HeldButton(.left, session: session, size: size)
            HeldButton(.right, session: session, size: size)
            HeldButton(.lookBack, session: session, size: round)
            Spacer(minLength: 0)
            HeldButton(.handbrake, session: session, size: round)
            HeldButton(.brake, session: session, size: size)
            HeldButton(.throttle, session: session, size: size)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct HeldButton: View {
    @Environment(\.gameStyle) private var style
    let control: DrivingControl
    let session: DriveSession
    let size: CGFloat

    init(_ control: DrivingControl, session: DriveSession, size: CGFloat) {
        self.control = control
        self.session = session
        self.size = size
    }

    var body: some View {
        PedalControl(session: session, control: control, size: size, style: style)
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.23), radius: 5, y: 2)
    }
}

extension DrivingControl {
    var icon: SFSymbol {
        switch self {
            case .left: .arrowLeft
            case .right: .arrowRight
            case .handbrake: .exclamationmarkBrakesignal
            case .brake: .chevronDown2
            case .throttle: .chevronUp2
            case .lookBack: .arrowTrianglehead2ClockwiseRotate90CameraFill
        }
    }

    var title: LocalizedStringResource {
        switch self {
            case .left: .controlSteerLeft
            case .right: .controlSteerRight
            case .handbrake: .controlHandbrake
            case .brake: .controlBrake
            case .throttle: .controlThrottle
            case .lookBack: .controlLookBack
        }
    }
}

/// Each thumb owns its touch until lift, cancellation or departure from
/// the expanded hit area. A quick second tap has no zoom recognizer.
private struct PedalControl: UIViewRepresentable {
    let session: DriveSession
    let control: DrivingControl
    let size: CGFloat
    let style: GameStyle

    func makeUIView(context _: Context) -> HoldControl {
        HoldControl(session: session, pedal: control)
    }

    func updateUIView(_ view: HoldControl, context _: Context) {
        view.apply(style, size: size)
        view.reflectHold()
    }

    static func dismantleUIView(_ view: HoldControl, coordinator _: Void) {
        view.setHeld(false)
    }
}

final class HoldControl: UIControl {
    private let symbol = UIImageView()
    private let pedal: DrivingControl
    private let session: DriveSession

    init(session: DriveSession, pedal: DrivingControl) {
        self.session = session
        self.pedal = pedal
        super.init(frame: .zero)
        isExclusiveTouch = false
        isAccessibilityElement = true
        accessibilityTraits = .button
        symbol.contentMode = .center
        symbol.isUserInteractionEnabled = false
        addSubview(symbol)
        layer.cornerCurve = .continuous
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Use init(session:pedal:)")
    }

    private var switchLabel: LocalizedStringResource? {
        guard session.instruments.track != nil else { return nil }
        switch pedal {
            case .left: return .trackSwitchLeft
            case .right: return .trackSwitchRight
            case .handbrake, .lookBack, .brake, .throttle: return nil
        }
    }

    func apply(_ style: GameStyle, size: CGFloat) {
        let label = switchLabel
        accessibilityLabel = String(localized: label ?? pedal.title)
        accessibilityHint = String(localized: label == nil ? .controlTouchHold : .trackChoose)
        switch pedal {
            case .lookBack, .handbrake:
                layer.cornerRadius = size * 0.5
                backgroundColor = UIColor(style.hud.glass)
            case .left, .right, .brake:
                layer.cornerRadius = size * 0.32
                backgroundColor = UIColor(style.hud.glass)
            case .throttle:
                layer.cornerRadius = size * 0.32
                backgroundColor = UIColor(style.orange)
        }
        layer.borderWidth = 1
        layer.borderColor = UIColor(style.hud.border).cgColor
        symbol.image = UIImage(
            systemSymbol: pedal.icon,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: size * 0.39, weight: .bold),
        )
        symbol.tintColor = .white
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        symbol.frame = bounds
    }

    func setHeld(_ down: Bool) {
        session.hold(pedal, down: down)
        reflectHold()
    }

    func reflectHold() {
        let down = session.fingerDown(pedal)
        guard down != isSelected else { return }
        isSelected = down
        transform = down ? CGAffineTransform(scaleX: 0.92, y: 0.92) : .identity
        alpha = down ? 0.76 : 1
        accessibilityTraits = down ? [.button, .selected] : .button
    }

    override func accessibilityActivate() -> Bool {
        if switchLabel != nil {
            setHeld(true)
            setHeld(false)
        } else {
            setHeld(!session.fingerDown(pedal))
        }
        return true
    }

    override func beginTracking(_: UITouch, with _: UIEvent?) -> Bool {
        setHeld(true)
        return true
    }

    override func continueTracking(_ touch: UITouch, with _: UIEvent?) -> Bool {
        continueHold(at: touch.location(in: self))
    }

    func continueHold(at point: CGPoint) -> Bool {
        // A keyboard reset can clear a finger while the control stays
        // mounted. Only a new touch may start a hold after that reset.
        guard session.fingerDown(pedal), bounds.insetBy(dx: -16, dy: -16).contains(point) else {
            setHeld(false)
            return false
        }
        return true
    }

    override func endTracking(_: UITouch?, with _: UIEvent?) {
        setHeld(false)
    }

    override func cancelTracking(with _: UIEvent?) {
        setHeld(false)
    }
}

#if DEBUG
    #Preview { Pedals(session: PreviewDrive.session(), width: 362).gameRoot() }
#endif
