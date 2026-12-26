import CoreGraphics
import Testing
@testable import WhereUI

struct AdaptivePaneArrangementTests {
    private let style = AdaptivePaneTestSupport.multiplePaneStyle

    @Test func portraitTabletopRetainsBrowseAndDetailColumns() {
        var geometry = AdaptivePaneTestSupport.portrait
        geometry.regions = [AdaptivePaneTestSupport.horizontalDivision]
        let columns = AdaptivePaneArrangement.columns(
            browseWidth: geometry.contentBounds.width / 2,
            spacing: 0,
        )
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == columns)
        geometry.layoutDirection = .rightToLeft
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == columns)
        // The combined minima fit, but a half-width calendar would be too narrow.
        geometry.bounds.size.width = style.minimumControlsWidth + style.minimumDetailWidth
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: style.minimumControlsWidth, spacing: 0))
        geometry.bounds.size.width -= 1
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == .compact)
    }

    @Test func landscapeHorizontalFoldsAlsoRetainColumns() {
        let geometry = AdaptivePaneTestSupport.landscapeTabletop
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: geometry.contentBounds.width / 2, spacing: 0))
    }

    @Test func aFlatDisplayIgnoresItsInactiveDivision() {
        var geometry = AdaptivePaneTestSupport.portrait
        var division = AdaptivePaneTestSupport.horizontalDivision
        division.isActive = false
        geometry.regions = [division]
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: style.minimumControlsWidth, spacing: 0))
    }

    @Test func verticalDivisionPositionsBothColumnsInPhysicalContainerCoordinates() {
        var geometry = AdaptivePaneGeometry(
            bounds: CGRect(x: 15, y: 0, width: 951, height: 669),
            insets: .init(top: 0, left: 12, bottom: 34, right: 84),
            regions: [.init(
                kind: .division,
                frame: CGRect(x: 471.5, y: 0, width: 32, height: 669),
                isActive: true,
            )],
            layoutDirection: .leftToRight,
        )
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: 444.5, spacing: 32))
        geometry.layoutDirection = .rightToLeft
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: 378.5, spacing: 32))
        geometry.regions[0].isActive = false
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: style.minimumControlsWidth, spacing: 0))
    }

    @Test func insufficientSpaceAndSinglePanePolicyCollapse() {
        var geometry = AdaptivePaneTestSupport.portrait
        geometry.bounds.size.width = style.minimumControlsWidth + style.minimumDetailWidth - 1
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == .compact)
        geometry = AdaptivePaneTestSupport.portrait
        geometry.regions = [AdaptivePaneTestSupport.horizontalDivision]
        var single = style
        single.panes = .single
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: single) == .compact)
    }

    @Test func sideBarsParticipateInTheFitDecision() {
        var geometry = AdaptivePaneTestSupport.portrait
        geometry.insets.left = 40
        geometry.insets.right = 84
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == .compact)
    }

    @Test func rightToLeftPlacesTheDetailWidthOnTheOppositeSide() {
        var geometry = AdaptivePaneTestSupport.portrait
        geometry.bounds.size.width = 780
        geometry.regions = [.init(
            kind: .division,
            frame: CGRect(x: 300, y: 0, width: 40, height: 951),
            isActive: true,
        )]
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) ==
            .columns(browseWidth: 300, spacing: 40))
        geometry.layoutDirection = .rightToLeft
        #expect(AdaptivePaneArrangement.resolve(geometry: geometry, style: style) == .compact)
    }
}
