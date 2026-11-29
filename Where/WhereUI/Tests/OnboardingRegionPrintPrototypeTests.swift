#if DEBUG
    import Foundation
    import RegionKit
    import Testing
    @testable import WhereUI

    @MainActor
    struct OnboardingRegionPrintPrototypeTests {
        @Test(arguments: ["en_US", "fr_FR", "fr"])
        func defaultsToTheFiftyStates(identifier: String) {
            let regions = Set(OnboardingRegionPrintPrototype
                .regions(for: Locale(identifier: identifier)))
            #expect(regions.count == 50)
            #expect(regions.contains(.california))
            #expect(regions.isDisjoint(with: RegionCatalog.shared.nodes.filter {
                $0.kind == .territory || $0.kind == .federalDistrict
            }.compactMap(\.region)))
        }

        @Test(arguments: ["fr_CA", "en_CA", "en_US@rg=cazzzz"])
        func canadianRegionIncludesProvincesAndTerritories(identifier: String) throws {
            let regions = Set(OnboardingRegionPrintPrototype
                .regions(for: Locale(identifier: identifier)))
            #expect(regions.count == 13)
            #expect(regions.contains(.ontario))
            let nunavut = try #require(Region(rawValue: "ca-NU"))
            #expect(regions.contains(nunavut))
            #expect(!regions.contains(.california))
        }
    }
#endif
