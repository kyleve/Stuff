import Foundation
@testable import MrReviewUI
import Testing
import UIKit

@MainActor
struct ReviewIconSelectionTests {
    @Test func everyBundledIconHasBothPreviewsAndRestoresThroughItsSystemName() async throws {
        let catalog = try ReviewIconCatalog.bundled.get()
        try #require(catalog.icons.map(\.assetName) == ["Dapper", "Original", "Editor"])
        let primary = try #require(catalog.icons.first)
        let setting = IconSetting()
        let model = ReviewIconSelection(setting)
        for icon in catalog.icons {
            let name = catalog.alternateName(for: icon)
            for dark in [false, true] {
                let url = try ReviewIconCatalog.previewURL(forAlternateIconName: name, dark: dark)
                #expect(url.deletingPathExtension().lastPathComponent == icon.imageName(dark: dark))
                #expect(catalog.selectedIcon(named: name)?.preview(dark: dark) != nil)
            }
            await model.select(icon)
            #expect(ReviewIconSelection(setting).current == name)
        }
        await model.select(primary)
        #expect(setting.changes == catalog.icons.dropFirst().map(\.assetName) + [nil])
        #expect(model.current == nil)
        #expect(throws: CocoaError.self) {
            try ReviewIconCatalog.previewURL(forAlternateIconName: "../unknown", dark: false)
        }
    }

    @Test func unsupportedDevicesAndRequestsDuringAChangeLeaveTheFirstDecisionAlone() async throws {
        let icons = try ReviewIconCatalog.bundled.get().icons
        try #require(icons.count >= 3)
        let setting = IconSetting()
        let model = ReviewIconSelection(setting)
        setting.supportsAlternateIcons = false
        await model.select(icons[1])
        #expect(setting.changes.isEmpty)
        setting.supportsAlternateIcons = true
        setting.duringChange = {
            #expect(model.changing == icons[1].id)
            await model.select(icons[2])
        }
        await model.select(icons[1])
        #expect(setting.changes == [icons[1].assetName])
        #expect(model.current == icons[1].assetName)
    }

    @Test func systemFailureKeepsTheLiveSelectionAndAllowsRetry() async throws {
        let catalog = try ReviewIconCatalog.bundled.get()
        let primary = try #require(catalog.icons.first)
        let alternate = try #require(catalog.icons.last)
        let setting = IconSetting()
        let model = ReviewIconSelection(setting)
        setting.alternateIconName = alternate.assetName
        model.refresh()
        #expect(model.current == alternate.assetName)
        setting.duringChange = { throw CocoaError(.userCancelled) }
        await model.select(primary)
        guard case let .failed(error) = model.status else {
            Issue.record("The picker swallowed the system error.")
            return
        }
        #expect((error as? CocoaError)?.code == .userCancelled)
        #expect(model.current == alternate.assetName)
        await model.select(primary)
        #expect(model.current == nil)
        #expect(setting.changes == [nil, nil])
    }
}

@MainActor
private final class IconSetting: ReviewIconSetting {
    var supportsAlternateIcons = true
    var alternateIconName: String?
    var changes: [String?] = []
    var duringChange: (@MainActor () async throws -> Void)?

    func setAlternateIconName(_ name: String?) async throws {
        changes.append(name)
        let pending = duringChange
        duringChange = nil
        try await pending?()
        alternateIconName = name
    }
}
