import Foundation
import MrReviewAPI

enum MarkdownTarget {
    static func isWeb(_ url: URL) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return false }
        return parts.scheme?.lowercased() == "https" && parts.host?.isEmpty == false &&
            parts.user == nil && parts.password == nil
    }

    /// Resolve logical path components without consulting the host filesystem or its working
    /// directory.
    static func path(_ link: URLComponents, from source: String, allowRoot: Bool) -> String? {
        guard link.scheme == nil, link.host == nil, !link.path.contains("\\"),
              !link.path.hasPrefix("//"), !link.path.hasPrefix("/") || allowRoot else { return nil }
        if link.path.isEmpty {
            return source
        }
        var components = link.path
            .hasPrefix("/") ? [] : Array(source.split(separator: "/").dropLast())
        for part in link.path.split(separator: "/") {
            switch part {
                case ".": continue
                case "..":
                    guard !components.isEmpty else { return nil }
                    components.removeLast()
                default: components.append(part)
            }
        }
        return components.joined(separator: "/")
    }

    static func repositoryURL(
        _ link: URL,
        repository: String,
        revision: String,
        from source: String,
    ) -> URL? {
        if isWeb(link) {
            return link
        }
        guard PullID.validRepository(repository), revision != ".", revision != "..",
              let parts = URLComponents(url: link, resolvingAgainstBaseURL: false),
              let path = path(parts, from: source, allowRoot: true),
              let blob = PullReader.sourceURL(
                  repository: repository,
                  revision: revision,
                  path: path,
                  lines: nil,
              ),
              var target = URLComponents(url: blob, resolvingAgainstBaseURL: false)
        else { return nil }
        target.percentEncodedQuery = parts.percentEncodedQuery
        target.percentEncodedFragment = parts.percentEncodedFragment
        return target.url
    }
}

enum PlanLinkTarget {
    case web(URL)
    case page(ReviewDocument, section: String?)
    case asset(ReviewAsset)
    case unavailable

    static func resolve(_ url: URL, from page: ReviewDocument, in content: ReviewContent) -> Self {
        if MarkdownTarget.isWeb(url) {
            return .web(url)
        }
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.query == nil,
              let path = MarkdownTarget.path(parts, from: page.path, allowRoot: false)
        else { return .unavailable }
        if let asset = content.assets.first(where: { $0.path == path }) {
            return .asset(asset)
        }
        if let page = content.pages.first(where: { $0.path == path }) {
            return .page(page, section: parts.fragment)
        }
        return .unavailable
    }
}
