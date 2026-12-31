import Metal
import simd

/// Owned by one game window. Never bind a reflection target as its
/// own input. The six street faces omit the player’s vehicle, while the wet road and
/// creek see the same wheel, lamp and traffic signal poses as the driver.
final class Renderer {
    private let queue: any MTLCommandQueue
    var device: any MTLDevice {
        queue.device
    }

    private let scenery: Scenery
    private let pipelines: Pipelines
    private let shadows: LightTargets
    private var targets: FrameTargets?
    private var needsMipmaps = true
    private var reflectionCycle = ReflectionCycle()

    private var reflectingWater = false

    func needsAnotherFrame(driving: Bool) -> Bool {
        reflectionCycle.isCapturing || (driving && reflectingWater)
    }

    init(
        device: any MTLDevice,
        library: any MTLLibrary,
        files: SceneFiles,
        map: DrivingMap,
        progress: LoadingProgress,
    ) async throws {
        guard let queue = device.makeCommandQueue() else { throw SceneError.unavailableMetal }
        self.queue = queue
        scenery = try await Scenery(files: files, map: map, device: device, progress: progress)
        try await progress(.lighting)
        pipelines = try Pipelines(device: device, library: library)
        shadows = try LightTargets(device: device)
    }

    func invalidateAfterInterruption() {
        needsMipmaps = true
        reflectionCycle = ReflectionCycle()
        reflectingWater = false
    }

    func encode(
        drive: Drive,
        view: Viewpoint,
        into output: any MTLTexture,
    ) throws -> any MTLCommandBuffer {
        guard let command = queue.makeCommandBuffer() else { throw SceneError.frameEncoding }
        command.label = "North Gower"
        if needsMipmaps {
            try scenery.textures.generateMipmaps(in: command)
        }
        if targets?.view.color.width != output.width || targets?.view.color.height != output
            .height
        {
            targets = try FrameTargets(
                device: queue.device,
                width: output.width,
                height: output.height,
            )
        }
        guard let targets else { throw SceneError.frameEncoding }
        try scenery.update(
            device: queue.device,
            around: drive.car.pose.position,
            season: drive.conditions.season,
            onRails: drive.car.journey != nil,
        )
        let aspect = Float(output.width) / Float(output.height)
        let lighting = Lighting(drive: drive, view: view, aspect: aspect, scenery: scenery)
        let vehicle = scenery.vehicles[drive.car.vehicle]
        let scene = SceneEncoder(
            command: command,
            pipelines: pipelines,
            scenery: scenery,
            targets: targets,
            shadows: shadows,
            lighting: lighting,
            vehicle: vehicle,
            transforms: drive.transforms(joints: vehicle.joints),
            doors: drive.car.doors.motion,
            signal: drive.signal,
            tracks: drive.tracks.sections,
            litCurve: drive.car.journey?.litCurve,
            device: queue.device,
        )
        var frame = lighting.frame
        let focus = drive.car.pose.position.atHeight(drive.car.plane.height)
        let light = SIMD3(frame.light.x, frame.light.y, frame.light.z)
        frame.shadow = .shadow(center: focus, light: light, width: 28, pixels: shadows.inner.width)
        frame.outerShadow = .shadow(
            center: focus,
            light: light,
            width: 140,
            pixels: shadows.outer.width,
        )
        try scene.depth(shadows.inner, frame: frame, matrix: frame.shadow)
        try scene.depth(shadows.outer, frame: frame, matrix: frame.outerShadow)

        let probe = StreetReflection(
            frame: frame,
            vehicle: drive.car.vehicle,
            conditions: drive.conditions,
            signal: scene.signal,
        )
        if let sweep = reflectionCycle.advance(to: probe) {
            let cube = shadows.nextProbe
            for face in sweep.faces {
                try scene.color(
                    cube,
                    frame: sweep.street.view(face: face, frame: frame),
                    pass: .probe,
                    face: face,
                )
            }
            if sweep.faces.upperBound == 6 {
                try command.generateMipmaps(cube.color)
                shadows.publishProbe()
            }
        }

        if drive.conditions.weather.effects.wetness > 0 {
            let road = reflection(around: focus.y, frame: frame)
            frame.roadMirror = road.projection
            try scene.color(targets.road, frame: road, pass: .mirror)
            try command.generateMipmaps(targets.road.color)
        }
        // Ripples continue when parked on a bridge. Keep the preview
        // frozen, just like its traffic lights and trip clock.
        reflectingWater = false
        if drive.conditions.season != .winter, let level = waterLevel(
            in: drive.map.survey,
            near: drive.car.pose.position,
        ) {
            reflectingWater = true
            let creek = reflection(around: level, frame: frame)
            frame.creekMirror = creek.projection
            try scene.color(targets.creek, frame: creek, pass: .mirror)
            try command.generateMipmaps(targets.creek.color)
        }
        try scene.color(targets.view, frame: frame, pass: .view)
        try command.generateMipmaps(targets.view.color)
        try scene.display(output, frame: frame)
        needsMipmaps = false
        return command
    }

    private func reflection(around height: Float, frame: NGFrame) -> NGFrame {
        var output = frame
        var reflection = matrix_identity_float4x4
        reflection.columns.1.y = -1
        reflection.columns.3.y = height * 2
        output.projection = frame.projection * reflection
        output.inverseProjection = reflection * frame.inverseProjection
        output.eye.y = height * 2 - frame.eye.y
        output.pass.x = height - 0.025
        output.pass.y = 1
        return output
    }

    private func waterLevel(in survey: Survey, near point: SIMD2<Float>) -> Float? {
        var best: Float = 128 * 128
        var level: Float?
        for stream in survey.waterways {
            for ring in stream.banks {
                for p in ring {
                    let distance = simd_distance_squared(SIMD2(p.x, p.y), point)
                    if distance < best {
                        level = p.z
                        best = distance
                    }
                }
            }
        }
        return level
    }
}

/// A new destination or sky needs all six faces immediately. Smaller
/// changes get one face per frame. Finish each sweep from a fixed origin
/// before checking for another change. At speed the car can travel several
/// metres while we build a cube.
struct ReflectionCycle {
    struct Sweep {
        let street: StreetReflection
        let faces: Range<Int>
    }

    private var capture: StreetReflection?
    private var next = 0

    var isCapturing: Bool {
        next > 0
    }

    mutating func advance(to street: StreetReflection) -> Sweep? {
        guard let previous = capture, street.vehicle == previous.vehicle,
              street.conditions == previous.conditions,
              simd_distance(street.center, previous.center) < 15,
              simd_dot(street.sun, previous.sun) > cos(Float.pi / 30)
        else {
            capture = street
            next = 0
            return Sweep(street: street, faces: 0 ..< 6)
        }
        if next > 0 {
            let face = next
            next = (next + 1) % 6
            return Sweep(street: previous, faces: face ..< (face + 1))
        }
        guard simd_distance(street.center, previous.center) > 2 ||
            simd_dot(street.sun, previous.sun) < cos(Float.pi / 1800) ||
            street.lights != previous.lights || street.signal != previous.signal else { return nil }
        capture = street
        next = 1
        return Sweep(street: street, faces: 0 ..< 1)
    }
}

struct StreetReflection {
    let vehicle: Vehicle
    let center: SIMD3<Float>
    let conditions: Conditions
    let sun, lights: SIMD3<Float>
    private let inverseCar, inverseFront, inverseRear: simd_float4x4
    private let joints: NGJoints
    let signal: SignalPhase

    init(frame: NGFrame, vehicle: Vehicle, conditions: Conditions, signal: SignalPhase) {
        self.vehicle = vehicle
        center = SIMD3(frame.focus.x, frame.focus.y + 1.3, frame.focus.z)
        sun = SIMD3(frame.sun.x, frame.sun.y, frame.sun.z)
        lights = SIMD3(frame.motion.x, frame.motion.y, frame.motion.z)
        inverseCar = frame.inverseCar
        inverseFront = frame.inverseFront
        inverseRear = frame.inverseRear
        joints = frame.joints
        self.conditions = conditions
        self.signal = signal
    }

    func view(face: Int, frame: NGFrame) -> NGFrame {
        let directions: [SIMD3<Float>] = [
            [1, 0, 0],
            [-1, 0, 0],
            [0, 1, 0],
            [0, -1, 0],
            [0, 0, 1],
            [0, 0, -1],
        ]
        let up: SIMD3<Float> = face == 2 ? [0, 0, -1] : face == 3 ? [0, 0, 1] : [0, 1, 0]
        var projection = simd_float4x4.perspective(degrees: 90, aspect: 1)
        projection.columns.0.x *= -1
        var result = frame
        result.projection = projection * .look(
            from: center,
            towards: center + directions[face],
            up: up,
        )
        result.inverseProjection = result.projection.inverse
        // A short tap on the brake can begin and end during one sweep.
        // Sample both the lamp state and its position at the sweep origin
        // so a single face cannot retain the flash after the car stops.
        result.motion = SIMD4(lights, frame.motion.w)
        result.inverseCar = inverseCar
        result.inverseFront = inverseFront
        result.inverseRear = inverseRear
        result.joints = joints
        result.eye = SIMD4(center, frame.eye.w)
        result.pass.z = 1
        return result
    }
}
