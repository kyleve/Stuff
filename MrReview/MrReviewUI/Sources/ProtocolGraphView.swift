import SwiftUI
import WebKit

/// Only application scripts enter this isolated content world. Review strings cross as data
/// arguments.
struct ProtocolGraphView: UIViewRepresentable {
    let graph: ProtocolGraph
    let selected: String?
    let side: String
    let choose: (String) -> Void
    let failure: (Error) -> Void
    @Environment(\.reviewStyle) private var style
    @Environment(\.self) private var environment
    private static let world = WKContentWorld.world(name: "MrReview.BuiltinProtocol")

    static let page = """
    <!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; base-uri 'none'; form-action 'none'; style-src 'unsafe-inline'">
    <style>body{margin:0;background:transparent}svg{display:block}text{font:var(--size) system-ui}.kind{font-size:0.85em}g{cursor:default}</style>
    </head><body><svg xmlns="http://www.w3.org/2000/svg"></svg></body></html>
    """

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        let controller = config.userContentController
        controller.add(context.coordinator, contentWorld: Self.world, name: "pick")
        switch ProtocolAssets.scripts {
            case let .success(scripts):
                for source in scripts {
                    controller.addUserScript(.init(
                        source: source,
                        injectionTime: .atDocumentEnd,
                        forMainFrameOnly: true,
                        in: Self.world,
                    ))
                }
            case let .failure(error):
                Task { @MainActor in failure(error) }
        }
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.navigationDelegate = context.coordinator
        view.loadHTMLString(Self.page, baseURL: nil)
        return view
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.update(self, webView)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.active = false
        webView.navigationDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: "pick",
            contentWorld: world,
        )
        webView.stopLoading()
    }

    private func css(_ color: Color) -> String {
        let resolved = color.resolve(in: environment)
        return "rgb(\(Int(resolved.red * 255)) \(Int(resolved.green * 255)) \(Int(resolved.blue * 255)))"
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private var parent: ProtocolGraphView
        private var rendered: Data?
        private var ready = false
        private var rendering = false
        private var request = 0
        var active = true

        init(_ parent: ProtocolGraphView) {
            self.parent = parent
        }

        func update(_ value: ProtocolGraphView, _ view: WKWebView) {
            parent = value
            request += 1
            guard ready, active, !rendering else { return }
            rendering = true
            Task {
                defer { rendering = false }
                do {
                    while active {
                        let current = request
                        let value = parent
                        if rendered != value.graph.data {
                            let payload = try JSONSerialization.jsonObject(with: value.graph.data)
                            _ = try await view.callAsyncJavaScript(
                                "protocolMap.mount(data)",
                                arguments: ["data": payload],
                                in: nil,
                                contentWorld: ProtocolGraphView.world,
                            )
                            rendered = value.graph.data
                        }
                        guard active else { return }
                        let colors: [String: Any] = [
                            "ink": value.css(.primary),
                            "paper": value.css(value.style.reader.paper),
                            "line": value.css(.secondary),
                            "accent": value.css(value.style.sidebar.selection),
                            "activeInk": value.css(value.style.sidebar.selectedText),
                            "size": UIFont.preferredFont(
                                forTextStyle: .subheadline,
                                compatibleWith: view.traitCollection,
                            ).pointSize,
                        ]
                        _ = try await view.callAsyncJavaScript(
                            "protocolMap.select(id,side,appearance)",
                            arguments: [
                                "id": value.selected ?? "",
                                "side": value.side,
                                "appearance": colors,
                            ],
                            in: nil,
                            contentWorld: ProtocolGraphView.world,
                        )
                        if request == current {
                            break
                        }
                    }
                } catch {
                    if active {
                        parent.failure(error)
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
            ready = true
            update(parent, webView)
        }

        func webViewWebContentProcessDidTerminate(_: WKWebView) {
            if active {
                parent.failure(WKError(.webContentProcessTerminated))
            }
        }

        func webView(
            _: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
        ) async
            -> WKNavigationActionPolicy
        {
            guard !ready, navigationAction.targetFrame?.isMainFrame == true,
                  navigationAction.request.url?.absoluteString == "about:blank"
            else { return .cancel }
            return .allow
        }

        func userContentController(
            _: WKUserContentController,
            didReceive message: WKScriptMessage,
        ) {
            guard active, message.frameInfo.isMainFrame, let id = message.body as? String,
                  !((parent.graph.sourceByNode[id] ?? []).isEmpty) else { return }
            parent.choose(id)
        }
    }
}
