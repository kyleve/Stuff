import Foundation
import Metal
@testable import NorthGower
import simd
import Testing

/// Keep only one copy of the full village resident during app-hosted tests.
@Suite(.serialized)
struct RendererTests {
    @Test @MainActor func aLateFrameCannotStopTheReplacementDrive() async throws {
        let prepared = try await PreparedGame.load { _ in }
        let host = GameHost()
        await host.load { _ in prepared }
        guard case let .loaded(first, _, _) = host.phase else {
            Issue.record("The prepared drive never reached its first frame.")
            return
        }
        first.firstFrame()
        first.hold(.throttle, down: true)
        host.frameFailed(SceneError.frameEncoding, in: first)
        #expect(!first.fingerDown(.throttle))
        guard case .failed(.drawing) = host.phase else {
            Issue.record("The frame failure was attributed to loading.")
            return
        }

        host.retry()
        await host.load { _ in prepared }
        guard case let .loaded(second, _, _) = host.phase else {
            Issue.record("Retry did not start a fresh drive.")
            return
        }
        #expect(second !== first)
        first.firstFrame()
        host.frameFailed(SceneError.frameEncoding, in: first)
        guard case let .loaded(current, _, _) = host.phase else {
            Issue.record("A late frame failed the new drive.")
            return
        }
        #expect(current === second)
        #expect(current.screen == .starting)
        current.firstFrame()
        #expect(current.screen == .driving)
    }

    /// Use a real drawable format and bundled shaders. Compare areas, not
    /// exact pixels, since the Simulator and phone have different sampling.
    @Test func villageAndCarReachTheDisplay() async throws {
        let device = try #require(MTLCreateSystemDefaultDevice())
        let files = try sceneFiles()
        let map = try files.drivingMap()
        let renderer = try await Renderer(
            device: device,
            library: device.makeDefaultLibrary(bundle: .main),
            files: files,
            map: map,
            progress: { _ in },
        )
        let date = try Date("2026-06-21T14:41:00Z", strategy: .iso8601)
        var drive = Drive(map: map, date: date)
        let day = try photograph(drive, renderer: renderer, width: 480, height: 288)
        // The bonnet and doors should occupy some of the centre of the
        // photograph, below the sky and above the tarmac.
        let body = day[(480 * 132) ..< (480 * 182)]
        func bluePaint(in slice: ArraySlice<SIMD4<UInt8>>) -> Int {
            slice.count { Int($0.x) > Int($0.y) + 12 && Int($0.y) > Int($0.z) + 25 }
        }
        #expect(bluePaint(in: body) > 1000)

        var tram = drive
        tram.selectVehicle(.gvb15g)
        for back in [false, true] {
            let view = try photograph(
                tram,
                renderer: renderer,
                width: 720,
                height: 432,
                backwards: back,
            )
            let skirt = view[(720 * 201) ..< (720 * 324)]
            // The shaded royal blue is much darker than the GT's cyan.
            // Compare channel ratios to keep the test valid in shadow.
            let blue = skirt.count {
                let b = Int($0.x)
                return b > 60 && 10 * b > 13 * Int($0.y) && 2 * b > 3 * Int($0.z)
            }
            #expect(blue > 1800, "Missing blue skirt on the 15G")
        }
        // The Boeing's orange band and the later red stripes extend down
        // both sides. Keep the patch larger than the lamps or route sign.
        for vehicle in [Vehicle.boeing, .breda, .siemens] {
            tram.selectVehicle(vehicle)
            for back in [false, true] {
                let view = try photograph(
                    tram,
                    renderer: renderer,
                    width: 660,
                    height: 360,
                    backwards: back,
                )
                let stripe = view[(660 * 126) ..< (660 * 252)].count { pixel in
                    let red = Int(pixel.z), green = Int(pixel.y), blue = Int(pixel.x)
                    let warm = red > 83 && red * 2 > 3 * max(green, blue)
                    let orange = 10 * green > 13 * blue
                    return warm && (orange == (vehicle == .boeing))
                }
                #expect(stripe > 850, "Missing Muni livery on \(vehicle)")
            }
        }

        // Compare the same parked view at the same simulated time. The
        // freshly uncovered treads and front steps should span more than
        // a brake light, even with a different reflection probe on each pass.
        var closed = tram
        closed.camera.rotate(delta: [0, 1])
        closed.camera.release()
        var open = closed
        open.toggleDoors()
        for _ in 0 ..< 16 {
            closed.advance(0.1, input: DriverInput(), date: date)
            open.advance(0.1, input: DriverInput(), date: date)
        }
        let shut = try photograph(closed, renderer: renderer, width: 660, height: 360)
        let boarding = try photograph(open, renderer: renderer, width: 660, height: 360)
        let changed = (660 * 130 ..< 660 * 250).count { i in
            abs(Int(shut[i].y) - Int(boarding[i].y)) > 48
        }
        #expect(changed > 1000, "The Siemens steps did not appear")

        // The nearest globe hangs above the grip. Its light and the warm
        // reflection on the handles should both follow the light switch.
        var cable = drive
        cable.selectVehicle(.powell)
        cable.camera.cycle()
        cable.select(.time(.night), date: date)
        let lampsOn = try photograph(cable, renderer: renderer, width: 480, height: 288)
        cable.toggleLights(date: date)
        cable.advance(0.1, input: DriverInput(), date: date)
        let lampsOff = try photograph(cable, renderer: renderer, width: 480, height: 288)
        let canopy = zip(lampsOn.prefix(480 * 86), lampsOff.prefix(480 * 86))
        #expect(canopy.count { $0.0.y > 185 && $0.1.y < 95 } > 60)
        let seats = zip(lampsOn.suffix(480 * 100), lampsOff.suffix(480 * 100))
        #expect(seats.count { Int($0.0.z) > Int($0.1.z) + 50 } > 1000)

        // Centre the chase camera to see the window above the lamps.
        // A single tail lamp is too small for this patch of illuminated red.
        var subway = drive
        subway.selectVehicle(.r68)
        for (width, height) in [(844, 1836), (1836, 844)] {
            let scene = try photograph(subway, renderer: renderer, width: width, height: height)
            let missing = scene.count { $0.x < 10 && $0.y < 10 && $0.z < 10 }
            #expect(missing < scene.count / 20, "Black tiles at \(width) × \(height)")
        }
        for _ in CameraMode.allCases {
            subway.camera.cycle()
        }
        func signPixels(backwards: Bool) throws -> Int {
            let view = try photograph(
                subway,
                renderer: renderer,
                width: 480,
                height: 288,
                backwards: backwards,
            )
            return view[(480 * 171) ..< (480 * 205)].count {
                $0.z > 165 && $0.x < 118 && $0.y < 106
            }
        }
        for end in [false, true] {
            #expect(try signPixels(backwards: end) > 30)
        }
        subway.select(.time(.night), date: date)
        subway.toggleLights(date: date)
        #expect(!subway.daylight.headlights)
        for end in [false, true] {
            #expect(try signPixels(backwards: end) > 30)
        }

        renderer.invalidateAfterInterruption()
        let resumed = try photograph(drive, renderer: renderer, width: 480, height: 288)
        #expect(abs(brightness(resumed) - brightness(day)) < brightness(day) / 100)

        drive.select(.time(.night), date: date)
        let night = try photograph(drive, renderer: renderer, width: 480, height: 288)
        func brightness(_ image: [SIMD4<UInt8>]) -> Int {
            image.reduce(0) { $0 + Int($1.y) }
        }
        #expect(brightness(night) * 2 < brightness(day))
        #expect(night.count { $0.y > 115 } > 400)
        #expect(night.count { $0.y < 36 } > night.count / 2)
        let signal = try #require(map.survey.starts
            .first { $0.name == "Roger Stevens & Fourth Line" })
        drive.reset(to: signal.pose)
        let lit = try photograph(drive, renderer: renderer, width: 480, height: 288)
        drive.toggleLights(date: date)
        for _ in 0 ..< 5 {
            drive.advance(0.1, input: DriverInput(), date: date)
        }
        let dark = try photograph(drive, renderer: renderer, width: 480, height: 288)
        // The beam reaches the stop line in front of the car. A change
        // confined to the lamp lenses cannot light this much pavement.
        let beam = zip(lit, dark).count { Int($0.0.y) > Int($0.1.y) + 15 }
        #expect(beam > 3000)
        drive.toggleLights(date: date)
        drive.select(.time(.dusk), date: date)
        drive.select(.weather(.wet), date: date)
        let wet = try photograph(drive, renderer: renderer, width: 264, height: 512)
        #expect(wet.count { $0.y > 115 } > 10000)
        #expect(wet.count { $0.y < 36 } > 1000)
        drive.select(.weather(.clear), date: date)
        let dry = try photograph(drive, renderer: renderer, width: 264, height: 512)
        let reflections = zip(wet, dry).count { Int($0.0.y) > Int($0.1.y) + 15 }
        #expect(reflections > 5000)
        drive.select(.season(.winter), date: date)
        let winter = try photograph(drive, renderer: renderer, width: 264, height: 512)
        #expect(brightness(winter) > brightness(dry) + brightness(dry) / 8)
        drive.select(.weather(.snow), date: date)
        for _ in 0 ..< 10 {
            drive.advance(0.1, input: DriverInput(throttle: 1), date: date)
        }
        _ = try photograph(drive, renderer: renderer, width: 264, height: 512)

        let bridge = try #require(map.survey.starts.first { $0.pin == .creek })
        drive.reset(to: bridge.pose)
        drive.select(.season(.summer), date: date)
        _ = try photograph(drive, renderer: renderer, width: 480, height: 288)
        #expect(renderer.needsAnotherFrame(driving: true))
        #expect(!renderer.needsAnotherFrame(driving: false))
        drive.select(.season(.winter), date: date)
        _ = try photograph(drive, renderer: renderer, width: 480, height: 288)
        #expect(!renderer.needsAnotherFrame(driving: true))

        // At this point on Edward Kidd the portrait orbit passes inside
        // an evergreen. The trunk used to fill the entire image.
        let crescent = try #require(map.survey.starts.first { $0.name == "Edward Kidd Crescent" })
        drive.reset(to: crescent.pose)
        drive.select(.season(.summer), date: date)
        drive.select(.time(.day), date: date)
        drive.camera.rotate(delta: [-288, 0])
        drive.camera.release()
        let orbit = try photograph(drive, renderer: renderer, width: 264, height: 574)
        let cabin = orbit[(264 * 269) ..< (264 * 344)]
        #expect(bluePaint(in: cabin) > 3500)
    }

    private func photograph(
        _ drive: Drive,
        renderer: Renderer,
        width: Int,
        height: Int,
        backwards: Bool = false,
    ) throws -> [SIMD4<UInt8>] {
        var trip = drive
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb,
            width: width,
            height: height,
            mipmapped: false,
        )
        desc.storageMode = .shared
        desc.usage = .renderTarget
        let target = try #require(renderer.device.makeTexture(descriptor: desc))
        let camera = trip.viewpoint(
            aspect: Float(width) / Float(height),
            backwards: backwards,
            dt: 0,
        )
        let command = try renderer.encode(drive: trip, view: camera, into: target)
        command.commit()
        command.waitUntilCompleted()
        if let error = command.error {
            throw error
        }
        var result = [SIMD4<UInt8>](repeating: .zero, count: width * height)
        try result.withUnsafeMutableBytes { buffer in
            let base = try #require(buffer.baseAddress)
            target.getBytes(
                base,
                bytesPerRow: width * 4,
                from: MTLRegionMake2D(0, 0, width, height),
                mipmapLevel: 0,
            )
        }
        return result
    }

    @Test func aPassingCameraKeepsGlassInFrontOfItsBacking() {
        // Use the pizza shop’s location to expose roundoff far from the
        // world origin. Test the tighter 5 mm gap found on houses here
        // instead of the shop’s 12 mm clearance.
        let glass = SIMD3<Float>(-414.51, 94.66, 639.13)
        let normal = simd_normalize(SIMD3<Float>(-96, 0, 83))
        let trim = glass - normal * 0.005
        let along = simd_cross(normal, SIMD3<Float>(0, 1, 0))
        for distance: Float in [19, 47, 128, 300] {
            for step in -12 ... 12 {
                let eye = glass + normal * distance + along * (5 + 0.018 * Float(step))
                let view = Viewpoint(
                    eye: [eye.x, 92.2, eye.z],
                    target: glass,
                    roll: 0,
                    verticalDegrees: 43,
                )
                let projection = view.projection(aspect: 16.0 / 9.0)
                let front = projection * SIMD4(glass, 1)
                let back = projection * SIMD4(trim, 1)
                #expect(front.z / front.w > back.z / back.w)
            }
        }
    }

    @Test func streetReflectionsUseOneOriginAndFollowParkedLights() throws {
        var cycle = ReflectionCycle()
        var frame = NGFrame()
        frame.sun = [0, 1, 0, 0]
        let green = SignalPhase(until: 16, fourth: .green, roger: .red)
        let red = SignalPhase(until: 39, fourth: .red, roger: .green)
        func capture(_ signal: SignalPhase, in vehicle: Vehicle = .opel) -> ReflectionCycle.Sweep? {
            cycle.advance(to: StreetReflection(
                frame: frame,
                vehicle: vehicle,
                conditions: Conditions(),
                signal: signal,
            ))
        }
        #expect(capture(green)?.faces == 0 ..< 6)
        #expect(!cycle.isCapturing)
        #expect(capture(green) == nil)
        #expect(capture(green, in: .r68)?.faces == 0 ..< 6)
        #expect(capture(green, in: .r68) == nil)
        #expect(capture(green)?.faces == 0 ..< 6)
        frame.motion.x = 1
        for index in 0 ..< 6 {
            frame.focus.x = Float(index)
            let pass = try #require(capture(green))
            #expect(pass.faces == index ..< (index + 1))
            #expect(pass.street.center.x == 0)
            #expect(cycle.isCapturing == (index < 5))
        }
        for _ in 0 ..< 6 {
            _ = capture(green)
        }
        #expect(capture(green) == nil)
        #expect(capture(red)?.faces == 0 ..< 1)
        for face in 1 ..< 6 {
            frame.motion.z = face == 4 ? 1 : 0
            frame.inverseCar.columns.3.x = Float(face)
            frame.inverseFront.columns.3.x = Float(face)
            frame.inverseRear.columns.3.x = -Float(face)
            frame.joints.front.x = Float(face) * 0.02
            frame.joints.rear.z = -Float(face) * 0.01
            let pass = try #require(capture(red))
            let view = pass.street.view(face: face, frame: frame)
            #expect(view.motion.z == 0)
            #expect(view.inverseCar.columns.3.x == 0)
            #expect(view.inverseFront.columns.3.x == 0)
            #expect(view.inverseRear.columns.3.x == 0)
            #expect(view.joints.front.x == 0)
            #expect(view.joints.rear.z == 0)
        }
        #expect(capture(red) == nil)
        frame.focus.x = 100
        #expect(capture(red)?.faces == 0 ..< 6)
    }
}
