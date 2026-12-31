/// Snapshot of the next unlocked junction for the driver's sign.
/// The previous set of lights can still be under the train.
struct TrackSign: Equatable {
    enum Direction: Equatable {
        case left
        case straight
        case right

        init(turn: Float) {
            if abs(turn) < 0.55 {
                self = .straight
            } else {
                self = turn < 0 ? .left : .right
            }
        }
    }

    enum Destination: Equatable {
        case junction(street: String, chosen: Direction, arms: [Direction])
        case end
    }

    let destination: Destination
    let metres: Int
    let backing: Bool
}

extension TrackSign {
    init(_ journey: RailJourney) {
        let next = journey.nextSwitch
        backing = journey.backing
        metres = Int(next.metres.rounded(.up))
        if let exit = next.selected {
            destination = .junction(
                street: exit.street,
                chosen: Direction(turn: exit.turn),
                arms: next.exits.map { Direction(turn: $0.turn) },
            )
        } else {
            destination = .end
        }
    }
}
