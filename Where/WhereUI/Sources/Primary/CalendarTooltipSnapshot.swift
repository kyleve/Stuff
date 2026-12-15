#if DEBUG
    import BroadwayUI
    import SnapshotKit
    import SwiftUI
    import WhereCore

    /// The production host draws over live calendar bands. A bounded viewport
    /// exercises the scrolling fallback at AX5.
    struct CalendarTooltipSnapshot: View, SnapshotProviding {
        private let fixture: CalendarInspectionFixture
        private let month: CalendarMonth
        @State private var inspection: CalendarInspection

        init() {
            let fixture = CalendarInspectionFixture()
            self.fixture = fixture
            month = fixture.month
            let inspection = CalendarInspection()
            inspection.target = BTooltipTarget(selection: fixture.day)
            _inspection = State(initialValue: inspection)
        }

        var body: some View {
            MonthGridView(month: month, focusedRegion: nil, report: fixture.report)
                .overlayPreferenceValue(CalendarDayFrames.self) { frames in
                    if let anchor = frames[fixture.day] {
                        HighlightedDay(
                            anchor: anchor,
                            month: month,
                            report: fixture.report,
                            inspection: inspection,
                        )
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
                .frame(height: 670, alignment: .top)
                .clipped()
                .background(.background)
                .whereTooltipContainer()
                .modifier(CalendarAttachmentPresenter(report: fixture.report, owner: fixture.day))
        }

        static var snapshots: [SnapshotCase] {
            for reduced in [false, true] {
                whereThemeSnapshot(
                    name: reduced ? "DayReduceTransparency" : "Day",
                    configurations: reduced ? .componentLightDark : .componentLightDark +
                        [.init(dynamicType: .accessibility5)],
                    measurementReadiness: .immediate,
                ) {
                    CalendarTooltipSnapshot()
                        .bTraitOverrides { traits, overrides in
                            var accessibility = traits.accessibility
                            accessibility.isReduceTransparencyEnabled = reduced
                            overrides.accessibility = accessibility
                        }
                }
            }
        }
    }

    private struct HighlightedDay: View {
        let anchor: Anchor<CGRect>
        let month: CalendarMonth
        let report: YearReportModel
        let inspection: CalendarInspection
        @Environment(\.stylesheet) private var stylesheet

        var body: some View {
            GeometryReader { proxy in
                let rect = proxy[anchor]
                RoundedRectangle(cornerRadius: stylesheet.calendar.regionBand.cornerRadius)
                    .strokeBorder(.tint)
                    .frame(width: rect.width, height: rect.height)
                    .modifier(CalendarInspectionTooltip(
                        inspection: inspection,
                        months: [month],
                        report: report,
                        focusedRegion: nil,
                        onReveal: { _ in },
                    ))
                    .position(x: rect.midX, y: rect.midY)
            }
        }
    }

    #Preview {
        CalendarTooltipSnapshot.snapshotPreviews
    }
#endif
