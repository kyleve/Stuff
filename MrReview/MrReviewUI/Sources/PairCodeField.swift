import SwiftUI

struct PairCodeField: View {
    @Binding var code: String
    @FocusState private var editing: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.launch.gap) {
            PairCodeLabel()
            // Keep one secure input mounted for paste, AutoFill and VoiceOver.
            // While editing, expose its real cursor and selection instead of
            // trying to position a second cursor over the six display slots.
            SecureField("Six-digit pairing code", text: $code, prompt: Text(""))
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .textFieldStyle(.plain)
                .font(ReviewFont.title2.monospacedDigit())
                .multilineTextAlignment(.center)
                .focused($editing)
                .frame(minHeight: style.launch.codeHeight)
                .foregroundStyle(editing ? Color.primary : Color.clear)
                .background {
                    if editing {
                        RoundedRectangle(cornerRadius: style.launch.codeRadius)
                            .fill(Color(.secondarySystemBackground))
                    }
                }
                .overlay {
                    if !editing {
                        CodeSlots(count: code.trimmingCharacters(in: .whitespacesAndNewlines).count)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { editing = true }
                .accessibilityHint(
                    "Enter or paste all six digits. The code is valid for five minutes.",
                )
        }
    }
}

private struct PairCodeLabel: View {
    var body: some View {
        let label = Text("Pairing code").font(ReviewFont.subheadline.weight(.semibold))
        let expiry = Text("Valid for 5 minutes").font(ReviewFont.caption)
            .foregroundStyle(.secondary)
        ViewThatFits(in: .horizontal) {
            HStack { label; Spacer(); expiry }
            VStack(alignment: .leading) { label; expiry }
        }
        .accessibilityHidden(true)
    }
}

private struct CodeSlots: View {
    let count: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.launch.gap) {
            ForEach(0 ..< 6, id: \.self) { i in
                Text(i < count ? "•" : "–")
                    .font(ReviewFont.title2)
                    .foregroundStyle(i < count ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: style.launch.codeRadius),
                    )
            }
        }
    }
}
