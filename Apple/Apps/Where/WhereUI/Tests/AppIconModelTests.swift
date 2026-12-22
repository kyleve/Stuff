import AccessibilitySnapshotParser
import Foundation
import SwiftUI
import TestHostSupport
import Testing
@testable import WhereUI

@MainActor
struct AppIconModelTests {
    private func options() -> [AppIconOption] {
        [
            AppIconOption(
                id: AppIconID("classic"),
                displayName: "Classic",
                assetName: "AppIcon",
                previewImageName: "AppIconClassic",
            ),
            AppIconOption(
                id: AppIconID("ocean"),
                displayName: "Ocean",
                assetName: "AppIconOcean",
                previewImageName: "AppIconOcean",
            ),
        ]
    }

    @Test func initialSelectionDerivesFromTheLiveIcon() {
        let setter = FakeIconSetter(alternateIconName: "AppIconOcean")
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )
        #expect(model.selectedID == AppIconID("ocean"))
    }

    @Test func mountedPickerFollowsTheCurrentModelSelection() async throws {
        let first = AppIconModel.preview()
        let original = try #require(first.selectedOption)
        let alternate = try #require(first.options.first { $0.id != original.id })
        let replacement = AppIconModel.preview(activeAlternateIconName: alternate.assetName)
        let host = UIHostingController(rootView: AppIconView(model: first).whereBroadwayRoot())
        try await show(host) { host in
            @MainActor func isSelected(_ name: String) -> Bool {
                HostedAccessibility.objects(in: host.view).contains {
                    $0.accessibilityLabel == name && $0.accessibilityTraits.contains(.selected)
                }
            }
            try await waitForAsync { isSelected(original.displayName) }
            host.rootView = AppIconView(model: replacement).whereBroadwayRoot()
            try await waitForAsync { isSelected(alternate.displayName) }
            #expect(!isSelected(original.displayName))
        }
    }

    @Test func changingIconInAppearanceUpdatesPersonalizationAndAllowsSwitchingBack() async throws {
        let setter = FakeIconSetter(alternateIconName: nil)
        let primaryName = "AppIcon"
        let icons = AppIconModel(primaryAppIconName: primaryName, setter: setter)
        let original = try #require(icons.selectedOption)
        let alternate = try #require(icons.options.first { $0.id != original.id })
        let navigation = SettingsView.Navigation()
        navigation.selectedRoute = SettingsRoute(.personalization)
        let root = SettingsDetailColumn(
            navigation: navigation,
            report: PreviewSupport.loadedYearReportModel(),
            iconModel: icons,
            minimumWidth: 0,
        )
        .environment(PreviewSupport.loadedSession())
        .environment(PreviewSupport.loadedModel())
        .whereBroadwayRoot()

        try await show(UIHostingController(rootView: root)) { host in
            // Keep the gallery's Appearance link and the icon row on screen.
            let view = try #require(host.view)
            defer { host.presentedViewController?.dismiss(animated: false) }
            view.frame.size.height = 2000
            view.layoutIfNeeded()
            @MainActor func tap(_ label: String, in view: UIView) async throws {
                try await activateHostedButton(label, in: view) { $0 == label }
            }
            // Accessibility can expose the next screen's buttons while UIKit is still
            // pushing or popping it. Present the picker only from the settled screen.
            @MainActor func openPicker(_ label: String) async throws {
                @MainActor func isSettled(_ controller: UIViewController) -> Bool {
                    controller.transitionCoordinator == nil && controller.children
                        .allSatisfy(isSettled)
                }
                try await waitForHostedState("Finish navigating to \(label)", in: view) {
                    HostedAccessibility.isVisible(label, in: view) && isSettled(host)
                }
                try await tap(label, in: view)
            }
            @MainActor func expectPreview(_ option: AppIconOption) async throws {
                let caption = String(localized: .settingsExplorePersonalizationCurrentIcon)
                try await waitForHostedState(
                    "Personalization shows \(option.displayName)",
                    in: view,
                ) {
                    HostedAccessibility.objects(in: view).contains {
                        $0.accessibilityLabel?.hasPrefix(option.displayName) == true
                            && $0.accessibilityLabel?.contains(caption) == true
                    }
                }
            }
            @MainActor func choose(_ option: AppIconOption) async throws {
                try await waitForHostedState("Present picker for \(option.displayName)", in: view) {
                    guard let picker = host.presentedViewController else { return false }
                    return picker.viewIfLoaded?.window != nil && !picker.isBeingPresented
                        && picker.transitionCoordinator == nil
                }
                let sheet = try #require(host.presentedViewController?.view)
                try await tap(option.displayName, in: sheet)
                try await tap(String(localized: .appIconSet), in: sheet)
                try await waitForHostedState("Apply \(option.displayName)", in: sheet) {
                    setter.alternateIconName == option
                        .alternateIconName(primaryAppIconName: primaryName)
                }
                try await tap(String(localized: .commonDone), in: sheet)
                try await waitForHostedState(
                    "Dismiss picker after setting \(option.displayName)",
                    in: sheet,
                ) {
                    host.presentedViewController == nil && sheet.window == nil
                }
            }
            try await expectPreview(original)
            try await tap(SettingsDestination.appearance.rowTitle, in: view)
            try await openPicker(AppearanceSettingsView.Item.appIcon.title)
            try await choose(alternate)
            try #require(navigation.path.count == 1)
            navigation.path.removeLast()
            try await expectPreview(alternate)
            try await openPicker(String(localized: .settingsExplorePersonalizationOpenIcon))
            try await choose(original)
            try await expectPreview(original)
        }
    }

    @Test func initialSelectionFallsBackToThePrimary() {
        let setter = FakeIconSetter(alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )
        #expect(model.selectedID == AppIconID("classic"))
    }

    @Test func nilLiveNameResolvesToANonClassicBuildPrimary() {
        let setter = FakeIconSetter(alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIconOcean",
            options: options(),
            setter: setter,
        )

        #expect(model.selectedID == AppIconID("ocean"))
    }

    @Test func selectedOptionMatchesTheLiveAlternateName() {
        let selected = AppIconCatalog.selectedOption(
            in: options(),
            current: "AppIconOcean",
            primaryAppIconName: "AppIcon",
        )
        #expect(selected?.id == AppIconID("ocean"))
    }

    @Test func selectedOptionFallsBackToThePrimaryWhenNil() {
        let selected = AppIconCatalog.selectedOption(
            in: options(),
            current: nil,
            primaryAppIconName: "AppIcon",
        )
        #expect(selected?.id == AppIconID("classic"))
    }

    @Test func selectedOptionFallsBackToThePrimaryForAnUnknownName() {
        // An alternate icon set by an older build but since dropped from the
        // manifest resolves to the primary rather than nothing.
        let selected = AppIconCatalog.selectedOption(
            in: options(),
            current: "AppIconGone",
            primaryAppIconName: "AppIcon",
        )
        #expect(selected?.id == AppIconID("classic"))
    }

    @Test func applySetsTheIconAndUpdatesSelection() async {
        let setter = FakeIconSetter(alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[1])

        #expect(setter.alternateIconName == "AppIconOcean")
        #expect(model.selectedID == AppIconID("ocean"))
        #expect(model.applyError == nil)
    }

    @Test func applyingThePrimaryClearsTheAlternateIcon() async {
        let setter = FakeIconSetter(alternateIconName: "AppIconOcean")
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[0])

        #expect(setter.alternateIconName == nil)
        #expect(model.selectedID == AppIconID("classic"))
    }

    @Test func classicIsAnAlternateWhenAnotherAssetIsPrimary() async {
        let setter = FakeIconSetter(alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIconOcean",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[0])

        #expect(setter.alternateIconName == "AppIcon")
        #expect(model.selectedID == AppIconID("classic"))
    }

    @Test func applyIsANoOpWhenAlreadySelected() async {
        let setter = FakeIconSetter(alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[0])

        #expect(setter.setCallCount == 0)
    }

    @Test func applySurfacesErrorsAndLeavesSelectionUnchanged() async {
        let setter = FakeIconSetter(alternateIconName: nil)
        setter.errorToThrow = FakeIconError.boom
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[1])

        #expect(model.selectedID == AppIconID("classic"))
        #expect(model.applyError != nil)
        #expect(model.isShowingError)

        model.isShowingError = false
        #expect(model.applyError == nil)
    }

    @Test func unsupportedDevicesDoNotAttemptAChange() async {
        let setter = FakeIconSetter(supportsAlternateIcons: false, alternateIconName: nil)
        let model = AppIconModel(
            primaryAppIconName: "AppIcon",
            options: options(),
            setter: setter,
        )

        await model.apply(options()[1])

        #expect(setter.setCallCount == 0)
        #expect(model.selectedID == AppIconID("classic"))
    }

    @Test func bundledManifestLoadsAndIsConsistent() throws {
        let options = try AppIconCatalog.load()

        #expect(options.isEmpty == false)
        #expect(options.contains { $0.id == AppIconID("classic") })
        #expect(options.contains { $0.assetName == "AppIcon" })

        let ids = options.map(\.id)
        #expect(Set(ids).count == ids.count)
        let assetNames = options.map(\.assetName)
        #expect(Set(assetNames).count == assetNames.count)
    }

    /// Guards the core manifest-driven invariant: every option the picker lists
    /// must have matching preview art bundled in WhereUI, or the grid/preview
    /// renders blank. (The app-target appiconsets live outside this test host,
    /// so their existence is covered by the app build / CI, not here.)
    @Test func everyOptionHasBundledPreviewArt() throws {
        let options = try AppIconCatalog.load()

        for option in options {
            #expect(
                AppIconCatalog.previewImageExists(named: option.previewImageName),
                "missing preview art \"\(option.previewImageName)\" for id \"\(option.id.rawValue)\"",
            )
        }
    }
}

private enum FakeIconError: Error {
    case boom
}

@MainActor
private final class FakeIconSetter: AlternateIconSetting {
    var supportsAlternateIcons: Bool
    private(set) var alternateIconName: String?
    var errorToThrow: (any Error)?
    private(set) var setCallCount = 0

    init(supportsAlternateIcons: Bool = true, alternateIconName: String? = nil) {
        self.supportsAlternateIcons = supportsAlternateIcons
        self.alternateIconName = alternateIconName
    }

    func setAlternateIconName(_ alternateIconName: String?) async throws {
        setCallCount += 1
        if let errorToThrow {
            throw errorToThrow
        }
        self.alternateIconName = alternateIconName
    }
}
