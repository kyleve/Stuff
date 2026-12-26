import SFSafeSymbols
import SwiftUI

struct ConditionsPanel: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let short: Bool

    var body: some View {
        let small = short || style.panel.stacked
        VStack(alignment: .leading, spacing: small ? 6 : 26) {
            ConditionsHeader(session: session, compact: small)
            ScrollView {
                ConditionsOptions(session: session, compact: small)
                    .padding(.horizontal, 1)
                    .padding(.vertical, 2)
            }
            .scrollBounceBehavior(.basedOnSize)
            if !small {
                DriveButton(title: .controlDrive, resume: session.resume)
            }
        }
        .foregroundStyle(.white)
        .padding(small ? 8 : style.panel.margin)
        .background(style.panel.background.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { session.resume() }
    }
}

private struct ConditionsHeader: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let compact: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                if !compact {
                    Text(.gamePlace).textCase(.uppercase).font(style.eyebrow)
                        .tracking(1.5).foregroundStyle(style.orange)
                }
                Text(.conditionsTitle).font(style.title).textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 4)
            if compact, !style.panel.stacked {
                DriveButton(title: .controlDrive, resume: session.resume).frame(width: 112)
            } else {
                ToolbarAction(title: .controlDrive, icon: .xmark, action: session.resume)
                    .buttonStyle(InstrumentStyle())
            }
        }
    }
}

#if DEBUG
    #Preview {
        ConditionsPanel(session: PreviewDrive.session(), short: false).frame(width: 375).gameRoot()
    }
#endif
