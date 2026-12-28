import Foundation

struct Reference {
    let path: String
    let fragment: String?

    /// Decode each URL component once. Encoded separators and dot traversal cannot
    /// create a second filesystem interpretation of an approved logical path.
    init?(_ link: String, from page: String) {
        let fields = link.components(separatedBy: "#")
        guard fields.count <= 2 else { return nil }
        if fields.count == 2 {
            guard let decoded = fields[1].removingPercentEncoding else { return nil }
            fragment = decoded.isEmpty ? nil : decoded
        } else {
            fragment = nil
        }
        let relative = fields[0]
        if relative.isEmpty {
            path = page
            return
        }
        guard !relative.hasPrefix("/"), !relative.contains("?"),
              !relative.contains(":") else { return nil }
        var parts = Array(page.components(separatedBy: "/").dropLast())
        for encoded in relative.components(separatedBy: "/") {
            if encoded == "." {
                continue
            }
            if encoded == ".." {
                guard parts.popLast() != nil else { return nil }
                continue
            }
            guard let name = encoded.removingPercentEncoding,
                  FileTree.component(name), !name.contains(":"),
                  !name.hasPrefix("."),
                  !["review", "cache", "caches", "node_modules"].contains(name.lowercased())
            else { return nil }
            parts.append(name)
        }
        guard !parts.isEmpty, parts.count <= 32 else { return nil }
        path = parts.joined(separator: "/")
    }

    static func isPhase(_ phase: String) -> Bool {
        phase.wholeMatch(of: /[0-9]{2}[a-z]*/) != nil
    }

    static func isNumbered(_ name: String) -> Bool {
        guard let separator = name.firstIndex(of: "-"),
              isPhase(String(name[..<separator])) else { return false }
        return name[name.index(after: separator)...].wholeMatch(of: /[^\/]+\.md/) != nil
    }

    static func mediaType(_ path: String) -> String? {
        switch (path as NSString).pathExtension.lowercased() {
            case "svg": "image/svg+xml"
            case "png": "image/png"
            case "jpg", "jpeg": "image/jpeg"
            case "gif": "image/gif"
            case "webp": "image/webp"
            case "json": "application/json"
            case "csv": "text/csv"
            case "tsv": "text/tab-separated-values"
            case "txt": "text/plain"
            default: nil
        }
    }

    static func slug(_ text: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(.nonBaseCharacters)
            .union(CharacterSet(charactersIn: "-_ "))
        return String(String
            .UnicodeScalarView(text.lowercased().unicodeScalars.filter(allowed.contains)))
            .replacingOccurrences(of: " ", with: "-")
    }

    static func pageID(_ path: String) -> String {
        Identity.key([
            "page",
            path.precomposedStringWithCanonicalMapping,
        ])
    }

    static func assetID(_ path: String) -> String {
        Identity.key([
            "asset",
            path.precomposedStringWithCanonicalMapping,
        ])
    }
}
