import simd

private func linear(_ hex: Int) -> SIMD3<Float> {
    func channel(_ value: Int) -> Float {
        let s = Float(value & 255) / 255
        return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
    }
    return SIMD3(channel(hex >> 16), channel(hex >> 8), channel(hex))
}

private func mix<T: SIMD>(_ start: T, _ end: T, _ factor: Float) -> T where T.Scalar == Float {
    start + (end - start) * factor
}

/// Time and weather affect the sun, cloud panorama, hemisphere fill,
/// atmospheric extinction and the ground reflected into the chassis.
private struct Illumination {
    let direction: SIMD3<Float>
    let key, sky, ground, haze: SIMD4<Float>
    let slope: Float

    init(daylight: Daylight, conditions: Conditions) {
        let sun = daylight.sun.direction
        let dusk = daylight.twilight
        let dark = daylight.night
        let overcast = conditions.weather.effects.overcast
        let mist = conditions.weather.effects.mist
        let sunHeight = SIMD3(sun.x, max(0.126, sun.y), sun.z)
        let moon = simd_normalize(SIMD3<Float>(-0.56, 0.64, -0.3))
        direction = simd_normalize(mix(simd_normalize(sunHeight), moon, dark))
        slope = min(tan(47.9 * Float.pi / 180) * hypot(sun.x, sun.z) / max(0.2, sun.y), 1.46)

        func color(_ day: Int, _ evening: Int, _ night: Int) -> SIMD3<Float> {
            mix(mix(linear(day), linear(evening), dusk), linear(night), dark)
        }
        func intensity(_ day: Float, _ evening: Float, _ night: Float) -> Float {
            let value = day + dusk * (evening - day)
            return value + dark * (night - value)
        }

        var tint = color(0xFFECCC, 0xFFAC61, 0xA0C6FF)
        var sunPower = intensity(4.31, 1.16, 0.42)
        var ambient = color(0xC4DCFF, 0x97B8F7, 0x668FCC)
        var reflected = color(0x958464, 0xDD8465, 0x37304A)
        var fill = intensity(1.85, 1.24, 0.74)
        var horizon = color(0xBDCDDC, 0xDF897A, 0x273456)
        var density = intensity(0.00104, 0.0027, 0.0041)
        switch conditions.season {
            case .summer, .spring: break
            case .autumn: tint = mix(tint, linear(0xFFD597), 0.87 * (1 - dusk))
            case .winter:
                reflected = color(0xD7E2EA, 0xCEABC0, 0x385483)
                sunPower *= 0.75 + 0.25 * dark
                tint = mix(tint, linear(0xFFF5EB), 0.67 * (1 - dusk))
        }
        if overcast > 0 {
            let cloud = color(0xA4B5CC, 0x917D80, 0x374565)
            let amount = overcast + (0.94 - overcast) * dark
            horizon = mix(horizon, cloud, amount + (0.93 - amount) * mist)
            density = 0.002 + overcast * 0.0043 + dark * 0.0018
            density += (0.0135 - density) * mist * mist
            sunPower *= 1 - 0.92 * overcast
            tint = mix(tint, linear(0xA0C6FF), overcast)
            ambient = mix(ambient, linear(0xBBCFE9), overcast * (1 - 0.88 * dark))
            fill *= 1 + overcast * (0.37 - dark * 0.2)
        }
        key = SIMD4(tint * (sunPower / .pi), 0)
        sky = SIMD4(ambient * (fill / .pi), 0)
        ground = SIMD4(reflected * (fill / .pi), 0)
        haze = SIMD4(horizon, density)
    }
}

struct Lighting {
    let frame: NGFrame
    let lamps: [NGLamp]

    init(drive: Drive, view: Viewpoint, aspect: Float, scenery: Scenery) {
        let time = drive.daylight
        let options = drive.conditions
        let car = drive.car
        let illumination = Illumination(daylight: time, conditions: options)
        let effects = options.weather.effects
        let center = car.pose.position.atHeight(car.plane.height)
        let mask = scenery.landscape.mask.origin
        let nearby = scenery.lights.filter { time.lamps > 0 && simd_distance_squared(
            $0.position,
            center,
        ) < ($0.porch ? 102 * 102 : 160 * 160) }
        lamps = nearby.sorted { simd_distance_squared($0.position, center) < simd_distance_squared(
            $1.position,
            center,
        ) }
        .prefix(36).map {
            NGLamp(
                lamp: SIMD4($0.position, $0.porch ? 4.6 : 111),
                spill: SIMD4($0.spill, $0.porch ? 49 : 529),
            )
        }

        var result = NGFrame()
        result.projection = view.projection(aspect: aspect)
        result.inverseProjection = result.projection.inverse
        let chassis = car.chassis
        let body = car.body(on: drive.suspension)
        let front = car.rig.front.cab.transform
        let rear = car.rig.rear.cab.transform
        // The lamps pitch with their own cabs. Spray follows the trailing
        // axle in either direction, independent of suspension travel.
        result.inverseCar = chassis.inverse
        let trailing = car.speed > 0 ? car.rig.rear : car.rig.front
        result.spray = chassis * trailing.truck.transform
        result.front = body * front
        result.rear = body * rear
        result.inverseFront = result.front.inverse
        result.inverseRear = car.rig.isStraight ? result.inverseFront : result.rear.inverse
        if !car.rig.isStraight, let pins = car.spec.hinges {
            /// The ground shader mirrors the rear half into positive forward distances.
            func turns(_ end: Articulation.End, side: Float) -> SIMD4<Float> {
                let inner = side * end.link.heading
                let outer = side * (end.cab.heading - end.link.heading)
                return SIMD4(sin(inner), cos(inner), sin(outer), cos(outer))
            }
            result.joints = NGJoints(
                pivots: SIMD4(pins.link?.inner ?? 0, pins.link?.outer ?? 0, 1, 0),
                front: turns(car.rig.front, side: 1),
                rear: turns(car.rig.rear, side: -1),
            )
        }
        result.eye = SIMD4(view.eye, drive.seconds)
        result.sun = SIMD4(time.sun.direction, illumination.slope)
        result.light = SIMD4(illumination.direction, 0)
        result.sunlight = illumination.key
        result.skylight = illumination.sky
        result.bounce = illumination.ground
        result.haze = illumination.haze
        result.sky = SIMD4(time.twilight, time.night, time.lamps, effects.overcast)
        result.weather = SIMD4(
            effects.wetness,
            effects.mist,
            options.weather == .rain ? 1 : 0,
            options.weather == .snow ? 1 : 0,
        )
        let flags: SIMD3<Float> = switch options.season {
            case .spring: [1, 0, 0]
            case .summer: [0, 0, 0]
            case .autumn: [0, 1, 0]
            case .winter: [0, 0, 1]
        }
        result.season = SIMD4(flags, scenery.landscape.paintRow)
        let spec = car.spec
        result.focus = SIMD4(center, spec.wheelbase / 2)
        result.hull = SIMD4(spec.width / 2, spec.length / 2, spec.height, 0)
        result.headlamp = SIMD4(spec.head.x, spec.head.y, spec.head.z, 0)
        result.marker = SIMD4(spec.tail.x, spec.tail.y, spec.tail.z, 0)
        result.tyres = SIMD4(
            spec.front.track / 2,
            spec.front.halfWidth,
            spec.rear.track / 2,
            spec.rear.halfWidth,
        )
        let markers = switch car.vehicle.family {
            case .opel: time.headlights
            case .r68, .gvb15g, .muni, .powell: true
        }
        result.motion = SIMD4(
            drive.suspension.opening >= 1 ? 1 : 0,
            markers ? 1 : 0,
            car.brakes ? 1 : 0,
            car.offRoad ? 0 : car.speed,
        )
        result.patch = SIMD4(Float(mask.x), Float(mask.y), center.x.rounded(), center.z.rounded())
        result.pass.w = Float(min(8, lamps.count))
        frame = result
    }
}
