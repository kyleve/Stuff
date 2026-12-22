import BumperBowlingCore

enum WhereComponent: String, ComponentKey {
    case periscope
    case loggingTests
    case installerKit
    case installerKitUI
    case regionKit
    case whereCore
    case wherePresentation
    case whereWidgetUI
    case whereUI
    case whereIntents
    case app
    case widgets
    case shareExtension
    case regionViewer
}

let bumper = BumperProject {
    Included {
        "Apple/Shared/Periscope/PeriscopeCore/Sources"
        "Apple/Shared/Periscope/PeriscopeMacros/Sources"
        "Apple/Shared/Periscope/PeriscopeTools/Sources"
        "Apple/Shared/Periscope/PeriscopeUI/Sources"
        "Apple/Shared/Periscope/PeriscopeCore/Tests"
        "Apple/Shared/Periscope/PeriscopeMacros/Tests"
        "Apple/Shared/Periscope/PeriscopeTools/Tests"
        "Apple/Shared/Periscope/PeriscopeUI/Tests"
        "Apple/Shared/InstallerKit/Sources"
        "Apple/Shared/InstallerKit/Tests"
        "Apple/Shared/InstallerKitUI/Sources"
        "Apple/Shared/InstallerKitUI/Tests"
        "Apple/Apps/Where/RegionKit/Sources"
        "Apple/Apps/Where/RegionKit/Tests"
        "Apple/Apps/Where/WhereCore/Sources"
        "Apple/Apps/Where/WhereCore/Tests"
        "Apple/Apps/Where/WherePresentation/Sources"
        "Apple/Apps/Where/WherePresentation/Tests"
        "Apple/Apps/Where/WhereWidgetUI/Sources"
        "Apple/Apps/Where/WhereWidgetUI/Tests"
        "Apple/Apps/Where/WhereUI/Sources"
        "Apple/Apps/Where/WhereUI/Tests"
        "Apple/Apps/Where/WhereIntents/Sources"
        "Apple/Apps/Where/WhereIntents/Tests"
        "Apple/Apps/Where/Where/Sources"
        "Apple/Apps/Where/Where/Tests"
        "Apple/Apps/Where/WhereWidgets/Sources"
        "Apple/Apps/Where/WhereShareExtension/Sources"
        "Apple/Apps/Where/RegionViewer/Sources"
    }

    Excluded {
        ".build"
        "Derived"
        "DerivedData"
    }

    Architecture(WhereComponent.self) {
        Component(.periscope) {
            Owns("Apple/Shared/Periscope/PeriscopeCore/Sources")
            Owns("Apple/Shared/Periscope/PeriscopeMacros/Sources")
            Owns("Apple/Shared/Periscope/PeriscopeTools/Sources")
            Owns("Apple/Shared/Periscope/PeriscopeUI/Sources")
            Modules("PeriscopeCore", "PeriscopeMacros", "PeriscopeTools", "PeriscopeUI")
        }

        Component(.installerKit) {
            Owns("Apple/Shared/InstallerKit/Sources")
            Modules("InstallerKit")
            MayDependOn(.periscope)
            Applies(.whereFoundationLayer)
        }

        Component(.installerKitUI) {
            Owns("Apple/Shared/InstallerKitUI/Sources")
            Modules("InstallerKitUI")
            MayDependOn(.installerKit)
            Applies(.wherePresentationLayer)
        }

        Component(.loggingTests) {
            Owns("Apple/Shared/Periscope/PeriscopeCore/Tests")
            Owns("Apple/Shared/Periscope/PeriscopeMacros/Tests")
            Owns("Apple/Shared/Periscope/PeriscopeTools/Tests")
            Owns("Apple/Shared/Periscope/PeriscopeUI/Tests")
            Owns("Apple/Shared/InstallerKit/Tests")
            Owns("Apple/Shared/InstallerKitUI/Tests")
            Owns("Apple/Apps/Where/RegionKit/Tests")
            Owns("Apple/Apps/Where/WhereCore/Tests")
            Owns("Apple/Apps/Where/WherePresentation/Tests")
            Owns("Apple/Apps/Where/WhereWidgetUI/Tests")
            Owns("Apple/Apps/Where/WhereUI/Tests")
            Owns("Apple/Apps/Where/WhereIntents/Tests")
            Owns("Apple/Apps/Where/Where/Tests")
            MayDependOn(
                .periscope,
                .installerKit,
                .installerKitUI,
                .regionKit,
                .whereCore,
                .wherePresentation,
                .whereWidgetUI,
                .whereUI,
                .whereIntents,
                .app,
                .widgets,
                .shareExtension,
                .regionViewer,
            )
        }

        Component(.regionKit) {
            Owns("Apple/Apps/Where/RegionKit/Sources")
            Modules("RegionKit")
            MayDependOn(.periscope)
            Applies(.whereFoundationLayer)
            DoesNotUse("CoreLocation")
        }

        Component(.whereCore) {
            Owns("Apple/Apps/Where/WhereCore/Sources")
            Modules("WhereCore")
            MayDependOn(.periscope, .installerKit, .regionKit)
            Applies(.whereDomainLayer)
        }

        Component(.wherePresentation) {
            Owns("Apple/Apps/Where/WherePresentation/Sources")
            Modules("WherePresentation")
            MayDependOn(.regionKit, .whereCore)
            Applies(.wherePresentationLayer)
        }

        Component(.whereWidgetUI) {
            Owns("Apple/Apps/Where/WhereWidgetUI/Sources")
            Modules("WhereWidgetUI")
            MayDependOn(.regionKit, .whereCore, .wherePresentation)
            Applies(.wherePresentationLayer)
        }

        Component(.whereUI) {
            Owns("Apple/Apps/Where/WhereUI/Sources")
            Modules("WhereUI")
            MayDependOn(
                .periscope,
                .installerKit,
                .installerKitUI,
                .regionKit,
                .whereCore,
                .wherePresentation,
                .whereWidgetUI,
            )
            Applies(.wherePresentationLayer)
        }

        Component(.whereIntents) {
            Owns("Apple/Apps/Where/WhereIntents/Sources")
            Modules("WhereIntents")
            MayDependOn(.periscope, .regionKit, .whereCore, .wherePresentation, .whereUI)
            Applies(.whereAdapterLayer)
            DoesNotUse("CoreLocation")
            DoesNotUse("BroadwayCore", "BroadwayUI")
        }

        Component(.app) {
            Owns("Apple/Apps/Where/Where/Sources")
            Modules("Where")
            MayDependOn(.periscope, .installerKit, .regionKit, .whereCore, .whereUI, .whereIntents)
            Applies(.whereHostLayer)
        }

        Component(.widgets) {
            Owns("Apple/Apps/Where/WhereWidgets/Sources")
            Modules("WhereWidgets")
            MayDependOn(.periscope, .regionKit, .whereCore, .whereWidgetUI)
            Applies(.whereAdapterLayer)
            DoesNotUse("BroadwayCore", "BroadwayUI")
        }

        Component(.shareExtension) {
            Owns("Apple/Apps/Where/WhereShareExtension/Sources")
            Modules("WhereShareExtension")
            MayDependOn(.periscope, .whereCore, .wherePresentation)
            Applies(.whereAdapterLayer)
        }

        Component(.regionViewer) {
            Owns("Apple/Apps/Where/RegionViewer/Sources")
            Modules("RegionViewer")
            MayDependOn(.periscope, .regionKit, .whereCore, .whereUI)
            Applies(.whereHostLayer)
        }
    }

    Rules {
        ApplyAssertions(.whereArchitecture)
        booleanCaseFallbackRule
        whereProjectRules
        periscopeAuthoringRules
    }
}
