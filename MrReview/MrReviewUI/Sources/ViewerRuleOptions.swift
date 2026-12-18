import SwiftUI

struct ViewerRuleOptions: View {
    let browser: PullViewerBrowser
    var body: some View {
        Section("Protocol visualizations") {
            Button(browser
                .protocolOverride ? "Remove protocol folder override" :
                "Enable protocol views for this PR")
            {
                Task { await browser.setOverride(!browser.protocolOverride) }
            }
            .disabled(browser.saving || browser.preview)
            Button(browser
                .preview ? "Use base visualization rules" :
                "Preview proposed visualization rules")
            {
                browser.changePreview()
            }
            if browser.preview {
                Text("Proposed views appear in Files until you return to the base rules.")
                    .font(ReviewFont.caption)
            }
            if let failure = browser.indexIssue {
                Text(verbatim: failure)
            }
        }
    }
}
