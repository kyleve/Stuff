import AccessibilitySnapshotParser
import RegionKit
import SwiftUI
import TestHostSupport
import Testing
import WhereCore
import WherePresentation
@testable import WhereUI

@MainActor
struct RegionSummaryCardTests {
    @Test func colorSpreadReachesTheOppositeCornerAndSkipsReselecting() {
        #expect(RegionInkChange(from: .orange, to: .orange) == nil)
        let size = CGSize(width: 350, height: 240)
        for center in [CGPoint(x: 300, y: 40), CGPoint(x: 50, y: 200)] {
            let radius = RegionInkChange.radius(from: center, in: size)
            #expect(abs(radius - hypot(CGFloat(300), CGFloat(200))) < 0.001)
        }
    }

    @Test func rapidSwatchesReplaceOnlyTheCurrentDraftColor() async throws {
        @Bindable var draft = PreviewSupport.primaryRegionDraft()
        let original = draft[appearanceFor: .california]
        let other = draft[appearanceFor: .newYork]
        let root = RegionAppearanceEditor(
            region: .california,
            appearance: $draft[appearanceFor: .california],
        ).whereBroadwayRoot()
        try await show(UIHostingController(rootView: root)) { host in
            let colors: [RegionColorToken] = [.indigo, .blue, .blue]
            for token in colors {
                let label = WhereFormat.regionColorAccessibility(token)
                try await activateHostedButton(label, in: host.view) { $0 == label }
                var expected = original
                expected.color = token
                #expect(draft[appearanceFor: .california] == expected)
            }
            #expect(draft[appearanceFor: .newYork] == other)
        }
    }

    @Test func artworkLoadIDSeparatesStaticArtworkFromPointRefreshes() throws {
        let recordedPointsID = try #require(
            PreviewSupport.loadedYearReportModel().primaryRegionLocations?.id,
        )
        let refreshedPointsID = try #require(
            PreviewSupport.loadedYearReportModel().primaryRegionLocations?.id,
        )
        let disabled = RegionArtworkLoadID(
            region: .newYork,
            variant: .regular,
            isEnabled: false,
            showsRecordedPoints: true,
            recordedPointsID: recordedPointsID,
        )
        let enabled = RegionArtworkLoadID(
            region: .newYork,
            variant: .regular,
            isEnabled: true,
            showsRecordedPoints: true,
            recordedPointsID: recordedPointsID,
        )
        let compact = RegionArtworkLoadID(
            region: .newYork,
            variant: .compact,
            isEnabled: true,
            showsRecordedPoints: true,
            recordedPointsID: recordedPointsID,
        )
        let refreshed = RegionArtworkLoadID(
            region: .newYork,
            variant: .regular,
            isEnabled: true,
            showsRecordedPoints: true,
            recordedPointsID: refreshedPointsID,
        )
        let pointsHidden = RegionArtworkLoadID(
            region: .newYork,
            variant: .regular,
            isEnabled: true,
            showsRecordedPoints: false,
            recordedPointsID: recordedPointsID,
        )
        let differentRegion = RegionArtworkLoadID(
            region: .california,
            variant: .regular,
            isEnabled: true,
            showsRecordedPoints: true,
            recordedPointsID: recordedPointsID,
        )

        #expect(disabled != enabled)
        #expect(enabled != compact)
        #expect(enabled != refreshed)
        #expect(enabled != pointsHidden)
        #expect(disabled.staticArtworkID != enabled.staticArtworkID)
        #expect(enabled.staticArtworkID != compact.staticArtworkID)
        #expect(enabled.staticArtworkID != differentRegion.staticArtworkID)
        #expect(enabled.staticArtworkID == refreshed.staticArtworkID)
        #expect(enabled.staticArtworkID == pointsHidden.staticArtworkID)
    }

    /// A region card's count can change with the card on screen, which runs an
    /// animated morph (`CardStyles.DayCountStyle`) rather than a cut — so
    /// re-render one with a new count and confirm the card survives the update.
    @Test func hostsAChangingDayCount() throws {
        func card(days: Int) -> RegionSummaryCard {
            RegionSummaryCard(regionDays: RegionDays(region: .california, days: days), year: 2026)
        }

        try show(UIHostingController(rootView: card(days: 148).whereBroadwayRoot())) { hosted in
            hosted.rootView = card(days: 149).whereBroadwayRoot()
            hosted.view.layoutIfNeeded()
            #expect(hosted.view != nil)
        }
    }
}
