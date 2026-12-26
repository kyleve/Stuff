import SwiftUI

struct ConditionsOptions: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 28) {
            ChoiceSection(
                label: .conditionsTime,
                session: session,
                compact: compact,
                rows: compact ? [
                    [.time(.local), .time(.sunset)],
                    [
                        .time(.day),
                        .time(.dusk),
                        .time(.night),
                    ],
                ] : [
                    [.time(.local)],
                    [.time(.sunset)],
                    [
                        .time(.day),
                        .time(.dusk),
                        .time(.night),
                    ],
                ],
            )
            ChoiceSection(label: .conditionsWeather, session: session, compact: compact, rows: [
                [.weather(.clear), .weather(.wet)],
                [
                    .weather(.rain),
                    .weather(.fog),
                    .weather(.snow),
                ],
            ])
            ChoiceSection(label: .conditionsSeason, session: session, compact: compact, rows: [
                Season.allCases.map(ConditionChoice.season),
            ])
        }
    }
}

private struct ChoiceSection: View {
    @Environment(\.gameStyle) private var style
    let label: LocalizedStringResource
    let session: DriveSession
    let compact: Bool
    let rows: [[ConditionChoice]]

    var body: some View {
        let gap: CGFloat = compact && !style.panel.stacked ? 4 : style.panel.spacing
        VStack(spacing: gap) {
            Eyebrow(label: label)
            ForEach(rows, id: \.self) { row in
                let layout = style.panel
                    .stacked ? AnyLayout(VStackLayout(spacing: style.panel.spacing)) :
                    AnyLayout(HStackLayout(spacing: gap))
                layout {
                    ForEach(row, id: \.self) { choice in
                        ConditionButton(choice: choice, session: session, paired: row.count == 2)
                    }
                }
            }
        }
    }
}

#if DEBUG
    #Preview {
        ConditionsOptions(session: PreviewDrive.session(), compact: true).frame(width: 366)
            .gameRoot()
    }
#endif
