import Foundation
import RegionKit
import Testing

struct RegionCatalogTimingTests {
    private var peakBytes: Int {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return usage.ru_maxrss
    }

    @Test func fiveCountryLoad() {
        let clock = ContinuousClock()
        let start = clock.now
        let five = RegionAttributor(for: RegionCatalog.shared.all.filter {
            ["fr", "gb", "de", "es", "it"].contains($0.rawValue)
        })
        print("Five-country load \(start.duration(to: clock.now)), peak RSS \(peakBytes) bytes")
        #expect(five.loadedRegions.count == 5)
    }

    @Test func bundledCatalogWorkload() async throws {
        let clock = ContinuousClock()
        let sample = Coordinate(latitude: 43.65, longitude: -79.38)
        let ids = RegionCatalog.shared.all
        let start = clock.now
        let tracked = RegionAttributor(for: [.california, .newYork])
        let trackedTime = start.duration(to: clock.now)
        let allStart = clock.now
        let all = RegionAttributor(for: ids)
        let allTime = allStart.duration(to: clock.now)
        let cardStart = clock.now
        let stamp = try await RegionArtwork.load(for: .init(region: .newYork, resolution: .small))
        let border = try await RegionArtwork.load(for: .init(region: .newYork, resolution: .micro))
        let watermark = try await RegionArtwork.load(for: .watermark(.newYork, including: []))
        let cardTime = cardStart.duration(to: clock.now)
        let mapStart = clock.now
        let map = try await RegionGeometryCatalog.displayGeometry(for: ids)
        let mapTime = mapStart.duration(to: clock.now)
        let lookupStart = clock.now
        let result = all.region(at: sample)
        let lookupTime = lookupStart.duration(to: clock.now)
        #expect(tracked.region(at: sample) == .other)
        #expect(result == .ontario)
        #expect(stamp != nil && border != nil && watermark != nil)
        #expect(!map.outlines.isEmpty)
        print(
            "RegionKit timing for \(ids.count) regions: default \(trackedTime), all \(allTime), card \(cardTime), map \(mapTime), Toronto lookup \(lookupTime), peak RSS \(peakBytes) bytes",
        )
    }
}
