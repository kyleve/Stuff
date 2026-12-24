import Foundation
import simd

struct Sun {
    private static let degree = Double.pi / 180
    let direction: SIMD3<Float>
    let altitude: Float

    init(altitude: Float, bearing: Float) {
        self.altitude = altitude
        let h = altitude * Float(Self.degree)
        let a = bearing * Float(Self.degree)
        direction = SIMD3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))
    }

    /// NOAA fractional year, in UTC. The village clock's daylight saving
    /// change affects the displayed hour only. No location access is needed.
    /// https://gml.noaa.gov/grad/solcalc/solareqns.PDF
    init(at date: Date, origin: Survey.Origin) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard let year = calendar.dateInterval(of: .year, for: date) else {
            preconditionFailure("The system date has no Gregorian year.")
        }
        let g = 2 * Double.pi * (date.timeIntervalSince(year.start) - 43200) / year.duration
        let minutes = 229.18 * (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g)
            - 0.014615 * cos(2 * g) - 0.040849 * sin(2 * g))
        let declination = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g)
            - 0.006758 * cos(2 * g) + 0.000907 * sin(2 * g)
            - 0.002697 * cos(3 * g) + 0.00148 * sin(3 * g)
        let utc = date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86400) / 60
        let hour = ((utc + minutes) / 4 + origin.longitude - 180) * Self.degree
        let latitude = origin.latitude * Self.degree
        let meridian = cos(declination) * cos(hour)
        let x = -cos(declination) * sin(hour)
        let y = sin(latitude) * sin(declination) + cos(latitude) * meridian
        let z = sin(latitude) * meridian - cos(latitude) * sin(declination)
        direction = SIMD3(Float(x), Float(y), Float(z))
        altitude = Float(asin(y) / Self.degree)
    }
}

enum TimeOfDay: CaseIterable {
    case local
    case sunset
    case day
    case dusk
    case night

    func sun(date: Date, origin: Survey.Origin, elapsed: Float) -> Sun {
        switch self {
            case .local: return Sun(at: date, origin: origin)
            case .day: return Sun(altitude: 37.32, bearing: 131.24)
            case .dusk: return Sun(altitude: -0.7, bearing: 266)
            case .night: return Sun(altitude: -15, bearing: 280)
            case .sunset:
                let progress = (elapsed / 180).clamped(0, 1)
                return Sun(altitude: 12 - 24 * progress, bearing: 253 + 26 * progress)
        }
    }
}

enum Season: CaseIterable {
    case spring
    case summer
    case autumn
    case winter
}

enum Weather: CaseIterable {
    case clear
    case wet
    case rain
    case fog
    case snow

    struct Effects {
        let overcast, wetness, grip, mist: Float
    }

    var effects: Effects {
        switch self {
            case .clear: Effects(overcast: 0, wetness: 0, grip: 1, mist: 0)
            case .wet: Effects(overcast: 0.35, wetness: 0.89, grip: 0.86, mist: 0)
            case .rain: Effects(overcast: 0.95, wetness: 1, grip: 0.72, mist: 0.19)
            case .fog: Effects(overcast: 0.82, wetness: 0, grip: 0.95, mist: 1)
            case .snow: Effects(overcast: 0.94, wetness: 0, grip: 0.78, mist: 0.42)
        }
    }
}

struct Conditions: Equatable {
    private(set) var time = TimeOfDay.local
    private(set) var weather = Weather.clear
    private(set) var season = Season.summer
    private var sunsetStart: Float = 0

    mutating func select(time: TimeOfDay, seconds: Float) {
        self.time = time
        sunsetStart = seconds
    }

    mutating func select(weather: Weather) {
        self.weather = weather
        if weather == .snow {
            season = .winter
        }
    }

    mutating func select(season: Season) {
        self.season = season
        if season != .winter, weather == .snow {
            weather = .clear
        }
    }

    var grip: Float {
        weather.effects.grip * (season == .winter ? 0.69 : 1)
    }

    func sun(date: Date, origin: Survey.Origin, seconds: Float) -> Sun {
        time.sun(date: date, origin: origin, elapsed: seconds - sunsetStart)
    }
}

struct Daylight {
    private(set) var sun: Sun
    private(set) var headlights: Bool
    private var lowVisibility: Bool

    private static func isDim(_ sun: Sun, _ weather: Weather) -> Bool {
        sun.altitude < 2 || weather.effects.mist > 0
    }

    init(sun: Sun, weather: Weather) {
        self.sun = sun
        lowVisibility = Self.isDim(sun, weather)
        headlights = lowVisibility
    }

    mutating func update(sun: Sun, weather: Weather, requested: Bool?) {
        self.sun = sun
        let low = Self.isDim(sun, weather)
        // The driver can toggle while waking the game after dusk. Apply a
        // missed visibility change and the explicit command in one step.
        headlights = requested ?? (low != lowVisibility ? low : headlights)
        lowVisibility = low
    }

    var twilight: Float {
        fade(from: 14, to: 0)
    }

    var night: Float {
        fade(from: -1, to: -10)
    }

    var lamps: Float {
        fade(from: 4, to: 0)
    }

    private func fade(from: Float, to: Float) -> Float {
        let t = ((sun.altitude - from) / (to - from)).clamped(0, 1)
        return t * t * (3 - 2 * t)
    }
}
