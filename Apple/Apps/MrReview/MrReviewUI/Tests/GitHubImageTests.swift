@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

struct GitHubImageTests {
    @Test func onlyPublicGitHubMediaIsEligibleForAutomaticPreview() throws {
        for address in [
            "https://media.githubusercontent.com/media/sample/Book/abc/shot.png",
            "https://raw.githubusercontent.com/sample/Book/abc/shot.png",
            "https://user-images.githubusercontent.com/1/shot.png",
        ] {
            let url = try #require(URL(string: address))
            #expect(GitHubImageLoader.supports(url))
        }
        for address in [
            "https://example.org/shot.png",
            "https://raw.githubusercontent.com/sample/Book/abc/file.swift",
            "https://media.githubusercontent.com.example.org/shot.png",
            "https://github.com/sample/Book/blob/abc/shot.png",
            "https://github.com/user-attachments/assets/../login",
            "https://token@raw.githubusercontent.com/file.png",
            "https://raw.githubusercontent.com:444/file.png",
            "https://raw.githubusercontent.com/file.png?token=private",
            "http://user-images.githubusercontent.com/1/shot.png",
            "file:///tmp/shot.png",
        ] {
            let url = try #require(URL(string: address))
            #expect(!GitHubImageLoader.supports(url))
        }
    }

    @Test func onlyAttachmentsMayRedirectToTheImageCDN() throws {
        let attachment =
            try #require(URL(string: "https://github.com/user-attachments/assets/\(UUID())"))
        let signed =
            try #require(
                URL(
                    string: "https://private-user-images.githubusercontent.com/1/shot.png?jwt=signature",
                ),
            )
        let other = try #require(URL(string: "https://example.org/shot.png"))
        let raw =
            try #require(URL(string: "https://raw.githubusercontent.com/sample/Book/a/shot.png"))
        #expect(GitHubImageLoader.supports(attachment))
        #expect(!GitHubImageLoader.supports(signed))
        #expect(GitHubImageLoader.allowsRedirect(from: attachment, to: signed))
        #expect(!GitHubImageLoader.allowsRedirect(from: attachment, to: other))
        #expect(!GitHubImageLoader.allowsRedirect(from: raw, to: signed))
        #expect(!GitHubImageLoader.allowsRedirect(from: signed, to: other))
    }

    @MainActor @Test func verifiesStaticRasterTypeAndBoundsBeforeDecoding() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        func png(width: CGFloat) -> Data {
            UIGraphicsImageRenderer(size: .init(width: width, height: 2), format: format)
                .pngData { _ in }
        }
        let small = png(width: 5)
        let image = try GitHubImageLoader.decode(small, mime: "image/png")
        #expect(image.size == CGSize(width: 5, height: 2))
        #expect(throws: URLError.self) {
            try GitHubImageLoader.decode(small, mime: "image/jpeg")
        }
        #expect(throws: URLError.self) {
            try GitHubImageLoader.decode(Data("<svg/>".utf8), mime: "image/png")
        }
        #expect(throws: URLError.self) {
            try GitHubImageLoader.decode(
                small + Data(count: GitHubImageLoader.byteLimit),
                mime: "image/png",
            )
        }
        #expect(throws: SnapshotPixels.Failure.self) {
            try GitHubImageLoader.decode(png(width: 20000), mime: "image/png")
        }
    }
}

@MainActor
struct GitHubGalleryTests {
    @Test func screenshotsStackWhenCrossingTheAccessibilityBoundary() async throws {
        let url = try #require(URL(string: "https://user-images.githubusercontent.com/1/shot.png"))
        let picture = UIGraphicsImageRenderer(size: .init(width: 10, height: 20)).image { _ in }
        let images = ["Before", "After"].map {
            GitHubMarkup.Image(label: $0, source: url, link: nil)
        }
        func content(_ size: DynamicTypeSize) -> some View {
            ScrollView {
                GitHubGallery(images: images)
            }
            .frame(width: 220)
            .environment(\.allowsGitHubPreviews, true)
            .environment(\.gitHubImageLoader, GitHubImageFixture { _ in picture })
            .reviewRoot()
            .dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(.xxxLarge))
        try await show(host) { host in
            @MainActor func frames() -> [CGRect] {
                let controls = hostedAccessibilityObjects(in: host.view)
                return images.compactMap { item in
                    controls.first { $0.accessibilityLabel == "Enlarge \(item.label)" }?
                        .accessibilityFrame
                }
            }
            try await waitForHostedState("Show the screenshots side by side", in: host.view) {
                let pair = frames()
                return pair.count == 2 && pair[0].maxX < pair[1].minX
            }
            host.rootView = content(.accessibility1)
            try await waitForHostedState("Stack the screenshots", in: host.view) {
                let pair = frames()
                return pair.count == 2 && pair[0].maxY < pair[1].minY
            }
        }
    }

    @Test func parkedReadsCancelAndTheOriginalLinkIsSeparateFromZoom() async throws {
        let source =
            try #require(URL(string: "https://user-images.githubusercontent.com/1/shot.png"))
        let original = try #require(URL(string: "https://github.com/sample/Book/blob/abc/shot.png"))
        let external = try #require(URL(string: "https://example.org/other.png"))
        let images = [
            GitHubMarkup.Image(label: "Discussion", source: source, link: original),
            GitHubMarkup.Image(label: "Other image", source: external, link: nil),
        ]
        let loader = HeldPreview()
        var opened: URL?
        func content(active: Bool, previews: Bool = true) -> some View {
            ScrollView {
                GitHubGallery(images: images)
            }
            .environment(\.reviewActive, active)
            .environment(\.allowsGitHubPreviews, previews)
            .environment(\.scenePhase, .active)
            .environment(\.gitHubImageLoader, loader)
            .environment(\.openURL, OpenURLAction { opened = $0; return .handled })
            .reviewRoot()
        }
        let host = UIHostingController(rootView: content(active: true, previews: false))
        try await show(host) { host in
            @MainActor func link(_ label: String) -> NSObject? {
                hostedAccessibilityObjects(in: host.view).first {
                    $0.accessibilityLabel == label && $0.accessibilityTraits.contains(.link)
                }
            }
            try await waitForHostedState("External image stays a link", in: host.view) {
                link("Other image") != nil
            }
            #expect(loader.requests.isEmpty)
            let fallback = try #require(link("Other image"))
            #expect(fallback.accessibilityActivate())
            #expect(opened == external)
            #expect(!hostedAccessibilityObjects(in: host.view).contains {
                $0.accessibilityLabel == "Loading Discussion"
            })

            host.rootView = content(active: false)
            try await waitForHostedState("Parked review has a placeholder", in: host.view) {
                hostedAccessibilityObjects(in: host.view).contains {
                    $0.accessibilityLabel == "Loading Discussion"
                }
            }
            #expect(loader.requests.isEmpty)

            host.rootView = content(active: true)
            try await waitForAsync { loader.pending != nil }
            defer { loader.finish() }
            host.rootView = content(active: false)
            try await waitForAsync { loader.cancelled }
            loader.finish()
            host.rootView = content(active: true)
            try await activateHostedButton("Enlarge screenshot", in: host.view) {
                $0 == "Enlarge Discussion"
            }
            #expect(loader.requests == [source, source])
            try await waitForAsync { host.presentedViewController?.view.window != nil }
            let sheet = try #require(host.presentedViewController)
            try await activateHostedButton("Close screenshot", in: sheet.view) { $0 == "Done" }
            try await waitForAsync { host.presentedViewController == nil }
            let caption = try #require(link("Discussion"))
            #expect(caption.accessibilityActivate())
            #expect(opened == original)
        }
    }
}

/// Let the first load finish despite cancellation, as a response already
/// handed to ImageIO can do after the reader switches to another review.
@MainActor
private final class HeldPreview: GitHubImageLoading {
    var requests: [URL] = []
    var pending: CheckedContinuation<Void, Never>?
    var cancelled = false

    func cachedImage(at _: URL) -> UIImage? {
        nil
    }

    func load(_ url: URL) async throws -> UIImage {
        requests.append(url)
        if requests.count == 1 {
            await withTaskCancellationHandler {
                await withCheckedContinuation { pending = $0 }
            } onCancel: {
                Task { @MainActor in self.cancelled = true }
            }
        }
        return UIGraphicsImageRenderer(size: .init(width: 10, height: 20)).image { _ in }
    }

    func finish() {
        pending?.resume()
        pending = nil
    }
}
