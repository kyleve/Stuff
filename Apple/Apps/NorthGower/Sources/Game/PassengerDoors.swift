/// The moving leaves are always on the right in the vehicle's forward
/// direction, including on the rear half of a double-ended car.
enum PassengerDoors: Equatable {
    enum Action {
        case locked
        case open
        case close
    }

    struct Motion {
        let clearance: Float
        let slide: Float
    }

    case closed
    case opening(Float)
    case open
    case closing(Float)

    static let duration: Float = 1.45

    var moving: Bool {
        switch self {
            case .open, .closed: false
            case .opening, .closing: true
        }
    }

    private var progress: Float {
        switch self {
            case .closed: 0
            case .open: 1
            case let .opening(t), let .closing(t): t
        }
    }

    var motion: Motion {
        /// Leave the gasket before sliding past the windows. Reversing
        /// follows the same path, even while the leaf is still lifting out.
        func ease(_ t: Float) -> Float {
            let u = min(max(t, 0), 1)
            return u * u * (3 - 2 * u)
        }
        return Motion(clearance: ease(progress / 0.22), slide: ease((progress - 0.17) / 0.83))
    }

    mutating func perform(_ action: Action) {
        switch action {
            case .locked: break
            case .open: self = .opening(progress)
            case .close: self = .closing(progress)
        }
    }

    mutating func advance(seconds: Float) {
        switch self {
            case .open, .closed: break
            case let .opening(t):
                let next = t + seconds / Self.duration
                self = next >= 1 ? .open : .opening(next)
            case let .closing(t):
                let next = t - seconds / Self.duration
                self = next <= 0 ? .closed : .closing(next)
        }
    }
}
