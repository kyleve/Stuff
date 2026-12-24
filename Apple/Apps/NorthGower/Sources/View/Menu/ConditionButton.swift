import SFSafeSymbols
import SwiftUI

struct ConditionButton: View {
    @Environment(\.gameStyle) private var style
    let choice: ConditionChoice
    let session: DriveSession
    let paired: Bool

    var body: some View {
        let selected = choice.selected(in: session.instruments.conditions)
        Button {
            session.select(choice, date: .now)
        } label: {
            HStack(spacing: 5) {
                if selected, style.panel.markSelections {
                    Image(systemSymbol: .checkmark)
                }
                ConditionLabel(choice: choice, paired: paired)
            }
        }
        .buttonStyle(PanelButtonStyle(kind: selected ? .selected : .tile))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ConditionLabel: View {
    let choice: ConditionChoice
    let paired: Bool

    var body: some View {
        let stack = paired ? AnyLayout(VStackLayout(spacing: 2)) :
            AnyLayout(HStackLayout(spacing: 6))
        stack {
            HStack(spacing: 5) {
                if let icon = choice.icon, !(paired && showsDetail) {
                    Image(systemSymbol: icon)
                }
                Text(choice.title)
                    .minimumScaleFactor(0.86)
            }
            if !paired, showsDetail {
                Spacer(minLength: 4)
            }
            if showsDetail {
                ConditionDetail(choice: choice)
            }
        }
        .padding(.horizontal, !paired && showsDetail ? 8 : 0)
    }

    private var showsDetail: Bool {
        switch choice {
            case .time(.local), .time(.sunset): true
            case .time(.day), .time(.dusk), .time(.night), .season, .weather: false
        }
    }
}

private struct ConditionDetail: View {
    let choice: ConditionChoice

    var body: some View {
        Group {
            switch choice {
                case .time(.local):
                    TimelineView(.everyMinute) { time in
                        Text(verbatim: TimeOfDay.villageTime(time.date))
                    }
                case .time(.sunset): Text(.conditionsSunsetLength)
                case .time(.day), .time(.dusk), .time(.night), .season, .weather: EmptyView()
            }
        }
        .font(.caption.weight(.semibold))
        .opacity(0.87)
    }
}

#if DEBUG
    #Preview { ConditionButton(
        choice: .weather(.clear),
        session: PreviewDrive.session(),
        paired: true,
    ).gameRoot() }
#endif
