import simd

enum Vehicle: String, CaseIterable {
    case opel
    case r68
    case gvb15g
    case boeing
    case breda
    case siemens

    /// The individual car selects its model, route, motor and tuning. Cars
    /// in a family share the same joint layout and driving presentation.
    enum Family {
        case opel
        case r68
        case gvb15g
        case muni
    }

    var hasPassengerDoors: Bool {
        switch family {
            case .opel: false
            case .r68, .gvb15g, .muni: true
        }
    }

    var family: Family {
        switch self {
            case .opel: .opel
            case .r68: .r68
            case .gvb15g: .gvb15g
            case .boeing, .breda, .siemens: .muni
        }
    }
}

/// Both the survey and the Metal scene require a complete set. A missing
/// vehicle is a catalog error, never a fallback to another vehicle's mesh.
struct Fleet<Element> {
    let opel: Element
    let r68: Element
    let gvb15g: Element
    let boeing, breda, siemens: Element

    subscript(vehicle: Vehicle) -> Element {
        switch vehicle {
            case .opel: opel
            case .r68: r68
            case .gvb15g: gvb15g
            case .boeing: boeing
            case .breda: breda
            case .siemens: siemens
        }
    }

    func map<Result>(_ transform: (Element) throws -> Result) rethrows -> Fleet<Result> {
        try Fleet<Result>(
            opel: transform(opel),
            r68: transform(r68),
            gvb15g: transform(gvb15g),
            boeing: transform(boeing),
            breda: transform(breda),
            siemens: transform(siemens),
        )
    }
}

extension Fleet: Decodable where Element: Decodable {}

/// Baked with the model so the two games use the same lamp positions,
/// steering geometry and obstacle clearance, including the scale of the trains.
struct VehicleSpec: Decodable {
    struct Axle: Decodable {
        let track, radius, z, halfWidth: Float
    }

    struct Probe: Decodable {
        let right, forward: Float
    }

    struct Point: Decodable {
        let x, y, z: Float
    }

    struct Hinges: Decodable {
        struct Link: Decodable {
            let inner, outer: Float
        }

        // The Muni cars meet directly over the central truck. Only the
        // five-section 15G has a suspended link on each side of the centre.
        let link: Link?
        let limit: Float
    }

    struct Handling: Decodable {
        let thrust, reverse, brake, emergency, lift: Float
        let maxSpeed, maxReverse, lock, steeringFalloff, steeringAxles, lateral: Float
    }

    let front, rear: Axle
    let wheelbase, length, width, height: Float
    let eye, head, tail: Point
    let probes: [Probe]
    let handling: Handling
    let hinges: Hinges?
}
