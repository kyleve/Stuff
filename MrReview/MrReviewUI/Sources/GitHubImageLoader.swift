import ImageIO
import SwiftUI

extension EnvironmentValues {
    @Entry var gitHubImageLoader: any GitHubImageLoading = GitHubImageLoader()
}

protocol GitHubImageLoading: Sendable {
    @MainActor func cachedImage(at url: URL) -> UIImage?
    func load(_ url: URL) async throws -> UIImage
}

/// Comment images come from untrusted Markdown. Never use the paired service's
/// session, a browser cookie or a saved GitHub credential for these requests.
struct GitHubImageLoader: GitHubImageLoading {
    static let byteLimit = 8 * 1024 * 1024

    func cachedImage(at _: URL) -> UIImage? {
        nil
    }

    static func supports(_ url: URL) -> Bool {
        guard let parts = secureURL(url), parts.query == nil else { return false }
        switch parts.encodedHost?.lowercased() {
            case "media.githubusercontent.com", "raw.githubusercontent.com",
                 "user-images.githubusercontent.com":
                return ["png", "jpg", "jpeg", "webp"].contains(url.pathExtension.lowercased())
            case "github.com":
                let prefix = "/user-attachments/assets/"
                return parts.percentEncodedPath.hasPrefix(prefix) &&
                    UUID(uuidString: String(parts.percentEncodedPath.dropFirst(prefix.count))) !=
                    nil
            default:
                return false
        }
    }

    /// A GitHub attachment can redirect once to a signed CDN URL. Never accept a
    /// signed URL from the comment itself or forward the original request headers.
    static func allowsRedirect(from source: URL, to target: URL) -> Bool {
        guard supports(source), source.host?.lowercased() == "github.com",
              let parts = secureURL(target) else { return false }
        return parts.encodedHost?.lowercased() == "private-user-images.githubusercontent.com"
            || parts.encodedHost?.lowercased() == "user-images.githubusercontent.com"
    }

    private static func secureURL(_ url: URL) -> URLComponents? {
        guard MarkdownTarget.isWeb(url),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.port == nil || parts.port == 443 else { return nil }
        return parts
    }

    @concurrent func load(_ url: URL) async throws -> UIImage {
        guard Self.supports(url) else { throw URLError(.unsupportedURL) }
        try Task.checkCancellation()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        let policy = ImagePolicy()
        let session = URLSession(configuration: configuration, delegate: policy, delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url, delegate: policy)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              http.expectedContentLength <= Self.byteLimit,
              let mime = http.mimeType, Self.formats[mime] != nil
        else { throw URLError(.badServerResponse) }

        // Content-Length can be absent, or smaller than the decompressed body.
        var data = Data()
        for try await byte in bytes {
            guard data.count < Self.byteLimit else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        try Task.checkCancellation()
        return try Self.decode(data, mime: mime)
    }

    private static let formats = [
        "image/png": "public.png",
        "image/jpeg": "public.jpeg",
        "image/webp": "org.webmproject.webp",
    ]

    static func decode(_ data: Data, mime: String) throws -> UIImage {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard data.count <= byteLimit, let format = formats[mime],
              let source = CGImageSourceCreateWithData(data as CFData, options),
              CGImageSourceGetType(source) as String? == format,
              CGImageSourceGetStatus(source) == .statusComplete,
              CGImageSourceGetCount(source) == 1,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, options)
              as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { throw URLError(.cannotDecodeContentData) }
        _ = try SnapshotPixels.count(width: width, height: height)

        // Preserve detail for zooming while bounding the decoded bitmap retained by each tile.
        let thumbnail = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnail),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
        else { throw URLError(.cannotDecodeContentData) }
        return UIImage(cgImage: image)
    }
}

private final class ImagePolicy: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
    ) async -> URLRequest? {
        guard let source = response.url, let target = request.url,
              GitHubImageLoader.allowsRedirect(from: source, to: target)
        else { return nil }
        return URLRequest(url: target)
    }

    func urlSession(
        _: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust
            ? (.performDefaultHandling, nil) : (.cancelAuthenticationChallenge, nil)
    }

    func urlSession(
        _ session: URLSession,
        task _: URLSessionTask,
        didReceive challenge: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        await urlSession(session, didReceive: challenge)
    }
}

#if DEBUG
    struct GitHubImageFixture: GitHubImageLoading {
        let lookup: @MainActor @Sendable (URL) -> UIImage?

        @MainActor func cachedImage(at url: URL) -> UIImage? {
            lookup(url)
        }

        func load(_ url: URL) async throws -> UIImage {
            guard let image = await lookup(url) else { throw URLError(.fileDoesNotExist) }
            return image
        }
    }
#endif
