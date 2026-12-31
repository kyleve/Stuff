import Compression
import Foundation
import simd

enum SceneError: Error {
    case invalidCatalog
    case invalidSlice(String, offset: Int)
    case invalidGeometry(String, offset: Int)
    case invalidImage(String)
    case missingSurface(String)
    case unavailableMetal
    case graphics(any Error)
    case missingShader(String)
    case allocation(String)
    case frameEncoding
}

struct Slice: Decodable {
    let offset, length, size: Int
}

/// Each slice is a raw DEFLATE stream. Map the source once and inflate
/// directly into its final destination, including shared Metal buffers.
struct Archive {
    let name: String
    let data: Data

    init(at url: URL) throws {
        name = url.lastPathComponent
        data = try Data(contentsOf: url, options: .mappedIfSafe)
    }

    func read(_ slice: Slice, into destination: UnsafeMutableRawBufferPointer) throws {
        guard slice.offset >= 0, slice.length > 0, slice.offset <= data.count - slice.length,
              slice.size > 0, slice.size == destination.count,
              let output = destination.baseAddress
        else {
            throw SceneError.invalidSlice(name, offset: slice.offset)
        }
        let written = data.withUnsafeBytes { buffer -> Int in
            guard let base = buffer.baseAddress else { return 0 }
            return compression_decode_buffer(
                output.assumingMemoryBound(to: UInt8.self),
                slice.size,
                base.advanced(by: slice.offset).assumingMemoryBound(to: UInt8.self),
                slice.length,
                nil,
                COMPRESSION_ZLIB,
            )
        }
        guard written == slice.size
        else { throw SceneError.invalidSlice(name, offset: slice.offset) }
    }

    func read(_ slice: Slice, byteCount: Int) throws -> Data {
        guard byteCount == slice.size, byteCount > 0, byteCount <= 64 * 1024 * 1024 else {
            throw SceneError.invalidSlice(name, offset: slice.offset)
        }
        var result = Data(count: byteCount)
        try result.withUnsafeMutableBytes { try read(slice, into: $0) }
        return result
    }
}

struct SceneFiles {
    let folder: URL
    let catalog: SceneCatalog
    let terrain: Archive
    let village: Archive
    let winter: Archive
    let groves: Archive

    init(folder: URL) throws {
        self.folder = folder
        let file = try Archive(at: folder.appending(path: "Catalog.ng"))
        guard file.data.count > 4 else { throw SceneError.invalidCatalog }
        let length = file.data
            .withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))) }
        let json = try file.read(
            Slice(offset: 4, length: file.data.count - 4, size: length),
            byteCount: length,
        )
        let contents = try JSONDecoder().decode(SceneCatalog.self, from: json)
        let maps = contents.maps
        let survey = contents.survey
        guard contents.version == 10, contents.hasValidRailway, maps.span == 3584, maps.side == 128,
              maps.resolution == 520,
              maps.patches.count == (maps.span / maps.side) * (maps.span / maps.side),
              maps.columns > 0, maps.columns <= 16384,
              maps.records.size.isMultiple(of: 16 * maps.columns),
              contents.sites.size == contents.shapes.size, contents.sites.size.isMultiple(of: 16),
              maps.rows.size.isMultiple(of: 24),
              survey.walkways.allSatisfy({ $0.corners.count == 4 }),
              let cycle = survey.signalCycle.last, cycle.until > 0,
              Vehicle.allCases.allSatisfy({ contents.hasValidModel(for: $0) }),
              contents.models.count.isMultiple(of: 2),
              contents.trees.allSatisfy({ (0 ..< contents.models.count / 2).contains($0.seed) })
        else {
            throw SceneError.invalidCatalog
        }
        catalog = contents
        terrain = try Archive(at: folder.appending(path: "Terrain.ng"))
        village = try Archive(at: folder.appending(path: "Village.ng"))
        winter = try Archive(at: folder.appending(path: "Winter.ng"))
        groves = try Archive(at: folder.appending(path: "Groves.ng"))
    }

    func drivingMap() throws -> DrivingMap {
        let span = catalog.maps.span
        var grid = [Int16](repeating: 0, count: (span + 1) * (span + 1))
        try grid.withUnsafeMutableBytes { try terrain.read(catalog.maps.height, into: $0) }
        let elevation = Elevation(span: span, heights: grid, bridges: catalog.survey.bridges)
        return DrivingMap(survey: catalog.survey, elevation: elevation, trees: catalog.trees)
    }
}

extension SceneCatalog {
    var hasValidRailway: Bool {
        let lines = survey.rails
        let longest = Vehicle.allCases.filter(\.canFollowTracks).map { survey.vehicles[$0].length }
            .max() ?? 0
        guard !railBeds.isEmpty,
              lines.contains(where: { $0.street != nil && $0.length >= Double(longest) + 1 })
        else { return false }
        var lamps = Set<Int>()
        for (index, line) in lines.enumerated() {
            guard line.points.first?.metres == 0, line.points.count >= 2,
                  zip(line.points, line.points.dropFirst()).allSatisfy({ $0.metres < $1.metres })
            else { return false }
            for reverse in [true, false] {
                let exits = reverse ? line.start : line.end
                for exit in exits {
                    guard lines.indices.contains(exit.line) else { return false }
                    let next = lines[exit.line]
                    let back = exit.reverse ? next.end : next.start
                    guard back.contains(where: { $0.line == index && $0.reverse != reverse })
                    else { return false }
                    if exits.count > 1 {
                        lamps.insert(exit.line)
                    }
                }
            }
        }
        // A run of single-exit bends must end at a choice or a buffer.
        // Validate these walks once before any driver can look ahead.
        for line in lines {
            for var exits in [line.start, line.end] {
                var remaining = lines.count * 2
                while exits.count == 1 {
                    guard remaining > 0 else { return false }
                    let exit = exits[0]
                    exits = exit.reverse ? lines[exit.line].start : lines[exit.line].end
                    remaining -= 1
                }
            }
        }
        return switchLamps.count == lamps.count && Set(switchLamps.map(\.line)) == lamps
    }

    fileprivate func hasValidModel(for vehicle: Vehicle) -> Bool {
        let car = vehicles[vehicle]
        let spec = survey.vehicles[vehicle]
        let expected = vehicle.joints
        guard (spec.hinges != nil) == expected.contains(.frontCab),
              (spec.hinges?.link != nil) == expected.contains(.frontLink) else { return false }
        if let hinges = spec.hinges {
            guard spec.front.z < 0, spec.rear.z == -spec.front.z,
                  spec.front.track == spec.rear.track, hinges.limit > 0, hinges.limit < .pi / 4
            else { return false }
            if let pins = hinges.link {
                guard pins.inner > 0, pins.outer > pins.inner,
                      pins.outer < -spec.front.z else { return false }
            }
        }
        guard spec.handling.maxSpeed > 0, spec.wheelbase > 0, spec.front.radius > 0,
              spec.rear.radius > 0,
              spec.front.track > 0, spec.rear.track > 0,
              -spec.front.z < spec.length / 2, spec.rear.z < spec.length / 2,
              abs(spec.rear.z - spec.front.z - spec.wheelbase) < 0.0001,
              spec.width > 0, spec.length > 0, spec.height > 0, !spec.probes.isEmpty,
              car.joints.count == expected.count, Set(car.joints.map(\.name)) == expected,
              car.joints.allSatisfy({ abs(simd_length($0.axis) - 1) < 0.001 })
        else { return false }
        func doors(_ geometry: Geometry) -> [Joint: Set<Geometry.DoorTravel>] {
            var bySection: [Joint: Set<Geometry.DoorTravel>] = [:]
            for draw in geometry.draws {
                if let joint = draw.joint, let travel = draw.door {
                    bySection[joint, default: []].insert(travel)
                }
            }
            return bySection
        }
        let travel = doors(car.mesh)
        guard vehicle.hasPassengerDoors == !travel.isEmpty, travel == doors(car.shadow),
              travel.values.joined().allSatisfy({
                  abs($0.clearance) < 0.25 && abs($0.slide) > 0 && abs($0.slide) < 1
              })
        else { return false }
        return [car.mesh, car.shadow].allSatisfy { model in
            model.draws.allSatisfy { $0.joint != nil } &&
                Set(model.draws.compactMap(\.joint)) == expected
        }
    }
}
