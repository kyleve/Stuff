import SwiftUI

struct ReaderLinkPresentation: ViewModifier {
    @Bindable var reader: ReaderState
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            .sheet(item: $reader.supplement) { asset in
                NavigationStack {
                    ScrollView { CodeBlock(text: asset.source ?? "").padding(style.reader.inset) }
                        .navigationTitle(asset.path)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar { Button("Done") { reader.supplement = nil } }
                }
            }
            .alert(
                "Passage unavailable",
                isPresented: Binding(
                    get: { reader.message != nil },
                    set: {
                        if !$0 {
                            reader.message = nil
                        }
                    },
                ),
            ) {
                Button("OK") {}
            } message: { Text(reader.message ?? "") }
    }
}
