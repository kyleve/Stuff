import RegionKit
import SnapshotKit
import SwiftUI
import WhereCore

#if DEBUG
    /// Standalone host for the same cards shown in the Locations panel.
    struct ElsewhereView: View {
        let report: YearReportModel
        let model: ElsewhereModel
        @State private var selection: ElsewhereRegion?

        var body: some View {
            NavigationStack {
                ElsewhereContent(
                    report: report,
                    model: model,
                    presentation: .standalone,
                    selection: $selection,
                )
                .navigationBarTitleDisplayMode(.inline)
            }
            .sheet(item: $selection) { item in
                ElsewhereDaysSheet(region: item.region, report: report, model: model)
            }
        }
    }

    extension ElsewhereView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            snapshot(
                name: "Loaded",
                report: PreviewSupport.elsewhereCatalogYearReportModel(),
                configurations: .fullContentScreenRepresentative,
            )
            snapshot(
                name: "Azores",
                report: PreviewSupport.elsewhereCatalogYearReportModel(
                    destination: Coordinate(latitude: 37.78, longitude: -25.5),
                ),
                configurations: .fullContentPhoneLightDark,
            )
            snapshot(
                name: "FlatLoaded",
                report: PreviewSupport.elsewhereCatalogYearReportModel(),
                configurations: .fullContentPhoneLightDark,
                theme: .alternate,
            )
            let hiddenDots = {
                let report = PreviewSupport.elsewhereCatalogYearReportModel()
                report.showsRecordedLocationDots = false
                return report
            }()
            snapshot(
                name: "DotsHidden",
                report: hiddenDots,
                configurations: .fullContentPhoneLightDark,
            )
            snapshot(
                name: "Empty",
                report: PreviewSupport.emptyYearReportModel(),
                configurations: .fullContentPhoneLightDark,
            )
            snapshot(
                name: "Failure",
                report: PreviewSupport.elsewhereCatalogYearReportModel(),
                configurations: .fullContentPhoneLightDark,
                resolver: FailingElsewhereResolver(),
            )
        }

        private static func snapshot(
            name: String,
            report: YearReportModel,
            configurations: [SnapshotConfiguration],
            theme: WhereTheme = .standard,
            resolver: (any ElsewhereResolving)? = nil,
        ) -> SnapshotCase {
            let cache = PreviewSupport.snapshotArtworkCache
            let model = ElsewhereModel(
                resolver: resolver ?? report.services.elsewhere,
                namer: PreviewPlaceNamer(),
            )
            return whereSnapshot(
                name: name,
                configurations: configurations,
                theme: theme,
                onReadyToMeasure: {
                    if let input = report.elsewhereInput {
                        await model.refresh(input)
                    }
                },
                prepareForCapture: {
                    await PreviewSupport.loadCardArtwork(
                        for: model.content(for: report.selectedYear)?.regions.map(\.region) ?? [],
                        cache: cache,
                    )
                },
            ) {
                ElsewhereView(report: report, model: model)
                    .environment(\.regionOutlinePathCache, cache)
            }
        }
    }

    #Preview { ElsewhereView.snapshotPreviews }

    extension ElsewhereView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.snapshots(
            ElsewhereView.self,
            title: "Elsewhere",
            navigationContainer: .none,
            routes: [.modal(to: RegionDaysView.flyoverID)],
        )
    }
#endif
