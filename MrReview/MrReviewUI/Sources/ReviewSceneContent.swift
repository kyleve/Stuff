import SwiftUI

/// Catalyst can restore a window without its value. WindowGroup's defaultValue
/// overload can trap before it calls the content closure. Accept the optional
/// binding and mount the reader immediately so it can receive a cold launch URL.
public struct ReviewSceneContent<Identity: Hashable, Content: View>: View {
    @Binding private var presented: Identity?
    @State private var lastIdentity: Identity
    private let content: (Identity) -> Content

    public init(
        _ presented: Binding<Identity?>,
        fallback: @autoclosure () -> Identity,
        @ViewBuilder content: @escaping (Identity) -> Content,
    ) {
        _presented = presented
        _lastIdentity = State(initialValue: presented.wrappedValue ?? fallback())
        self.content = content
    }

    public var body: some View {
        let identity = presented ?? lastIdentity
        content(identity)
            .id(identity)
            .onChange(of: presented, initial: true) {
                if let presented {
                    lastIdentity = presented
                } else {
                    // Keep openWindow(value:) and the routing table in agreement.
                    // Reuse the same identity if restoration clears the value again.
                    presented = lastIdentity
                }
            }
    }
}
