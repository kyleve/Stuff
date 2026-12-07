import SwiftUI

/// Report messages can include arbitrary quoted text. Give only explicit
/// GitHub pull-request URLs an action and keep all other text inert.
struct ClearanceMessage: View {
    let text: String

    var body: some View {
        Text(Self.linked(text)).textSelection(.enabled)
    }

    static func linked(_ source: String) -> AttributedString {
        var result = AttributedString(source)
        for word in source.split(whereSeparator: \.isWhitespace) {
            let candidate = String(word)
                .trimmingCharacters(in: CharacterSet(charactersIn: "()[],.<>"))
            guard let url = URL(string: candidate), url.scheme == "https", url.host == "github.com",
                  url.user == nil, url.password == nil, url.port == nil else { continue }
            let parts = url.pathComponents
            guard parts.count >= 5, parts[3] == "pull", let number = Int(parts[4]), number > 0,
                  let range = result.range(of: candidate) else { continue }
            result[range].link = url
        }
        return result
    }
}
