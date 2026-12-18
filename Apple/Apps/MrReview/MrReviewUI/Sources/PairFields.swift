import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PairFields: View {
    @Binding var draft: PairDraft
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let border = RoundedRectangle(cornerRadius: style.launch.radius)
        VStack(alignment: .leading, spacing: style.launch.spacing) {
            VStack(spacing: 0) {
                PairFieldRow(title: "Server address", symbol: .desktopcomputer) {
                    TextField(
                        "Server address",
                        text: $draft.address,
                        prompt: Text("From Terminal").foregroundStyle(style.launch.secondary),
                        axis: .vertical,
                    )
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .lineLimit(1 ... 6)
                    .fixedSize(horizontal: false, vertical: true)
                    PairAddressSummary(draft: draft)
                }
                Divider()
                PairFieldRow(title: "This device", symbol: draft.kind.symbol) {
                    TextField("This device", text: $draft.device, prompt: Text("Device name"))
                }
            }
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .background(style.deck.surface, in: border)
            .overlay {
                border.inset(by: -style.deck.keyline)
                    .strokeBorder(style.deck.edgeInk, lineWidth: style.deck.keyline)
                    .allowsHitTesting(false)
            }
            PairCodeField(code: $draft.code)
            if draft.request.code.count >= 6, !draft.request.isValid {
                Text("Use a short device name and enter exactly six digits.")
                    .font(ReviewFont.footnote)
            }
        }
    }
}

private struct PairFieldRow<Field: View>: View {
    let title: LocalizedStringKey
    let symbol: SFSymbol
    @ViewBuilder let field: Field
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.launch.rowInset) {
            Image(systemSymbol: symbol)
                .foregroundStyle(style.launch.secondary)
                .frame(minWidth: style.launch.iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(title).font(ReviewFont.caption).foregroundStyle(style.launch.secondary)
                    .accessibilityHidden(true)
                field
            }
        }.padding(style.launch.rowInset)
    }
}

private struct PairAddressSummary: View {
    let draft: PairDraft

    var body: some View {
        if let server = draft.server {
            // Show the canonical destination when the pasted text included
            // a port, a fingerprint or other formatting beyond the hostname.
            if draft.address != server.endpoint.host(),
               draft.address != server.endpoint.absoluteString
            {
                Text(verbatim: server.endpoint.absoluteString)
                    .font(ReviewFont.footnote.monospaced())
                    .textSelection(.enabled)
            }
        } else if !draft.address.isEmpty {
            Text(
                "Copy the full Tailscale name or the local address with its certificate fingerprint.",
            )
            .font(ReviewFont.footnote)
        }
    }
}
