import UIKit

enum DrivingControl: CaseIterable {
    case left
    case right
    case throttle
    case brake
    case handbrake
    case lookBack
}

enum DriverCommand: Equatable {
    case toggleTracks
    case changeTrack(RailJourney.Command)
    case map
    case garage
    case conditions
    case reset
    case camera
    case lights
    case doors
    case bell
    case instruments
    case sound
    case dismiss
}

private enum DrivingKey: Equatable {
    case hold(DrivingControl)
    case command(DriverCommand)

    init?(_ key: UIKeyboardHIDUsage) {
        switch key {
            case .keyboardA, .keyboardLeftArrow: self = .hold(.left)
            case .keyboardD, .keyboardRightArrow: self = .hold(.right)
            case .keyboardW, .keyboardUpArrow: self = .hold(.throttle)
            case .keyboardS, .keyboardDownArrow: self = .hold(.brake)
            case .keyboardSpacebar: self = .hold(.handbrake)
            case .keyboardB: self = .hold(.lookBack)
            case .keyboardX: self = .command(.changeTrack(.cycle))
            case .keyboardG: self = .command(.garage)
            case .keyboardC: self = .command(.camera)
            case .keyboardR: self = .command(.reset)
            case .keyboardH: self = .command(.lights)
            case .keyboardE: self = .command(.bell)
            case .keyboardO: self = .command(.doors)
            case .keyboardM, .keyboardP: self = .command(.map)
            case .keyboardT: self = .command(.conditions)
            case .keyboardV: self = .command(.instruments)
            case .keyboardEscape: self = .command(.dismiss)
            default: return nil
        }
    }

    func available(on screen: DriveSession.Screen) -> Bool {
        switch screen {
            case .starting: false
            case .driving: true
            case .map, .garage, .conditions:
                self == .command(.map) || self == .command(.conditions) ||
                    self == .command(.garage) || self == .command(.dismiss)
            case .credits: self == .command(.dismiss)
        }
    }
}

/// W and the up arrow can both be down while a finger steers. Remember
/// each physical key so one release never cancels another source of input.
struct DrivingControls {
    private var keys: [UIKeyboardHIDUsage: DrivingKey] = [:]
    private(set) var fingers: Set<DrivingControl> = []

    enum Press: Equatable {
        case unhandled
        case handled
        case perform(DriverCommand)
    }

    mutating func press(_ key: UIKeyboardHIDUsage, on screen: DriveSession.Screen) -> Press {
        guard keys[key] == nil else { return .handled }
        guard let action = DrivingKey(key), action.available(on: screen) else { return .unhandled }
        keys[key] = action
        switch action {
            case .hold(.left): return .perform(.changeTrack(.left))
            case .hold(.right): return .perform(.changeTrack(.right))
            case .hold: return .handled
            case let .command(command): return .perform(command)
        }
    }

    @discardableResult
    mutating func release(_ key: UIKeyboardHIDUsage) -> Bool {
        keys.removeValue(forKey: key) != nil
    }

    mutating func cancelHolds() {
        // Keep the command that opened a menu until key-up. Autorepeat
        // must not immediately close it or resume the car.
        keys = keys.filter { _, action in
            switch action {
                case .hold: false
                case .command: true
            }
        }
        fingers.removeAll()
    }

    mutating func hold(_ control: DrivingControl, down: Bool) {
        if down {
            fingers.insert(control)
        } else {
            fingers.remove(control)
        }
    }

    private func held(_ control: DrivingControl) -> Bool {
        fingers.contains(control) || keys.values.contains(.hold(control))
    }

    var input: DriverInput {
        DriverInput(
            turn: (held(.right) ? 1 : 0) - (held(.left) ? 1 : 0),
            throttle: held(.throttle) ? 1 : 0,
            brake: held(.brake) ? 1 : 0,
            handbrake: held(.handbrake),
            lookBack: held(.lookBack),
        )
    }
}
