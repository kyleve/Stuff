import Foundation
import SFSafeSymbols

extension TimeOfDay {
    var name: LocalizedStringResource {
        switch self {
            case .local: .conditionsLocal
            case .sunset: .conditionsSunset
            case .day: .conditionsDay
            case .dusk: .conditionsDusk
            case .night: .conditionsNight
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .local: .clock
            case .sunset: .sunset
            case .day: .sunMax
            case .dusk: .sunHorizon
            case .night: .moonStars
        }
    }

    static func villageTime(_ date: Date) -> String {
        guard let zone = TimeZone(identifier: "America/Toronto") else {
            preconditionFailure("The time zone for North Gower is unavailable.")
        }
        var clock = Date.FormatStyle.dateTime.hour().minute()
        clock.timeZone = zone
        return date.formatted(clock)
    }
}

extension Weather {
    var name: LocalizedStringResource {
        switch self {
            case .clear: .conditionsClear
            case .wet: .conditionsWet
            case .rain: .conditionsRain
            case .fog: .conditionsFog
            case .snow: .conditionsSnow
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .clear: .cloud
            case .wet: .drop
            case .rain: .cloudRain
            case .fog: .cloudFog
            case .snow: .snowflake
        }
    }
}

extension Season {
    var name: LocalizedStringResource {
        switch self {
            case .spring: .conditionsSpring
            case .summer: .conditionsSummer
            case .autumn: .conditionsAutumn
            case .winter: .conditionsWinter
        }
    }
}

extension CameraMode {
    func name(for vehicle: Vehicle) -> LocalizedStringResource {
        switch self {
            case .chase: .cameraChase
            case .driver:
                switch vehicle.family {
                    case .opel: .cameraHood
                    case .r68, .gvb15g, .muni, .powell: .cameraCab
                }
            case .overhead: .cameraOverhead
        }
    }
}

extension ConditionChoice {
    var title: LocalizedStringResource {
        switch self {
            case let .time(value): value.name
            case let .weather(value): value.name
            case let .season(value): value.name
        }
    }

    var icon: SFSymbol? {
        switch self {
            case let .time(value): value.symbol
            case let .weather(value): value.symbol
            case .season: nil
        }
    }

    func selected(in conditions: Conditions) -> Bool {
        switch self {
            case let .time(time): conditions.time == time
            case let .weather(weather): conditions.weather == weather
            case let .season(season): conditions.season == season
        }
    }
}
