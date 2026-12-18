import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct GitHubDiscussionStatus: View {
    let code: CodeReader

    var body: some View {
        Group {
            if code.checkDelivery {
                Button("Check delivery history") { code.open(.delivery(nil)) }
            }
            if let issue = code.state?.issue ?? code.issue {
                Text(verbatim: issue)
            }
            if let feedback = code.feedback {
                if !code.current {
                    Text("The PR moved. Open the current comparison to place these discussions.")
                }
                if let first = feedback.pending.first {
                    Link(
                        "Finish pending review on GitHub",
                        destination: code.pendingFocus
                            .flatMap { url in
                                feedback.pending.contains { $0.summary.url == url } ? url : nil
                            }
                            ?? first.summary.url,
                    )
                    Text(
                        "A review started elsewhere stays on GitHub. For a submission started here, check delivery history.",
                    )
                }
            } else if code.state == nil, code.issue == nil {
                ProgressView("Reading GitHub")
            } else if code.issue == nil, code.state?.issue == nil {
                Text("GitHub discussion is unavailable.")
            }
            if !code.review.plans.isEmpty {
                Text("Open Plans in the PR header for separate Git-backed discussions.")
                    .font(ReviewFont.footnote)
            }
        }
        .font(ReviewFont.callout)
    }
}
