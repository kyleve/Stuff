#if DEBUG
    import Testing
    @testable import WhereUI

    @MainActor
    struct WhereFlyoverCatalogTests {
        @Test func settingsGuideAnnotationFixturesDoNotAddInteractiveVariants() {
            let screen = InsightsAccuracyFeaturesView.flyoverData.screen(in: .preview())

            #expect(screen.variants.map(\.id.rawValue) == ["Default", "NoIssues"])
        }

        @Test func assemblesEveryColocatedRegistrationExactlyOnce() async throws {
            let world = try await WhereFlyoverWorld.build()
            let catalog = WhereFlyoverCatalog.make(world: world)
            let registered = catalog.screens.map(\.id)
            let declared = WhereFlyoverCatalog.registrations.map(\.id)

            #expect(catalog.isValid)
            #expect(Set(registered) == Set(declared))
            #expect(registered.count == declared.count)
            #expect(declared.count == Set(declared).count)
            let exportIdentifiers = catalog.screens.map(\.id.exportIdentifier)
            #expect(exportIdentifiers.count == Set(exportIdentifiers).count)
        }

        @Test func recordsOnlyForwardPushAndModalRoutes() async throws {
            let world = try await WhereFlyoverWorld.build()
            let catalog = WhereFlyoverCatalog.make(world: world)

            #expect(catalog.transitions.isEmpty == false)
            #expect(catalog.transitions.allSatisfy { transition in
                switch transition.kind {
                    case .push, .modal: true
                }
            })
        }

        @Test func widgetExportsRetainTheirPublishedScreenIDs() throws {
            let catalog = WhereFlyoverCatalog.make(world: .preview())
            let widgets = try #require(catalog.groups.first { $0.id.rawValue == "widgets" })

            #expect(widgets.root.exportIdentifier == "WhereUI.TodayWidgetView")
            #expect(widgets.screens.map(\.id.exportIdentifier) == [
                "WhereUI.TodayWidgetView",
                "WhereUI.WidgetCompatibilityView",
                "WhereUI.TodayInlineAccessoryView",
                "WhereUI.TodayCircularAccessoryView",
                "WhereUI.YearTotalsWidgetView",
                "WhereUI.YearTotalsRectangularAccessoryView",
            ])
        }
    }
#endif
