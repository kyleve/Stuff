import CreditKit
import MrReviewAPI
import MrReviewCore
import SwiftUI

public struct ReviewAboutPresentation: ViewModifier {
    @State private var presented = false

    public init() {}

    public func body(content: Content) -> some View {
        content
            .focusedSceneValue(\.showReviewAbout) { presented = true }
            .sheet(isPresented: $presented) {
                NavigationStack {
                    ReviewAbout().toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { presented = false }
                        }
                    }
                }.reviewRoot()
            }
    }
}

extension FocusedValues {
    @Entry var showReviewAbout: (() -> Void)?
}

struct ReviewAbout: View {
    var version = Bundle.main
        .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    var build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
    var api = ReviewBuild.id
    var report = ReviewCredits.bundled

    var body: some View {
        List {
            Section {
                LabeledContent("Version", value: version)
                LabeledContent("Build", value: build)
                LabeledContent("API", value: api)
                ReviewUpdateButton()
            }
            switch report {
                case let .success(manifest) where !manifest.credits.isEmpty:
                    CreditSection(title: "Libraries", credits: manifest.credits(ofKind: .library))
                    CreditSection(
                        title: "Development tools",
                        credits: manifest.credits(ofKind: .developmentTool),
                    )
                default:
                    Text(
                        "Credits unavailable. The installed license report is missing, empty or unreadable.",
                    )
            }
            if case let .success(release) = ProtocolAssets.release {
                CreditSection(title: "Visualization libraries", credits: release.credits)
            }
        }
        .navigationTitle("About Mr Review")
    }
}

private struct CreditSection: View {
    let title: String
    let credits: [SoftwareCredit]

    var body: some View {
        if !credits.isEmpty {
            Section(title) {
                ForEach(credits) { credit in
                    NavigationLink {
                        LicenseView(credit: credit)
                    } label: {
                        CreditLabel(credit: credit)
                    }
                }
            }
        }
    }
}

private struct CreditLabel: View {
    let credit: SoftwareCredit
    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: credit.name)
            Text(verbatim: "\(credit.version) · \(credit.license.name)").font(ReviewFont.caption)
                .foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true)
    }
}

private struct LicenseView: View {
    let credit: SoftwareCredit

    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                CreditLabel(credit: credit)
                Text(verbatim: credit.license.text).textSelection(.enabled)
                if let url = credit.homepageURL {
                    Link("Project website", destination: url)
                }
            }.padding()
        }.navigationTitle("License").navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
    import SnapshotKit

    enum AboutSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            SnapshotCase(name: "LongCredit", configurations: SnapshotConfiguration.combinations(
                devices: [.iPhoneFullContent],
                layoutTraits: [.phonePortrait],
            ), settle: .settledAtLeast(minDuration: 0.6)) {
                NavigationStack {
                    ReviewAbout(
                        version: "1.0",
                        build: "42",
                        api: "example",
                        report: .success(.init(credits: [
                            .init(
                                name: "A library with a long name that wraps across several lines on a phone",
                                kind: .library,
                                version: "1.2",
                                homepageURL: nil,
                                license: .init(name: "Example license", text: "Bundled notice"),
                            ),
                            .init(
                                name: "Build helper",
                                kind: .developmentTool,
                                version: "3.0",
                                homepageURL: nil,
                                license: .init(name: "Example license", text: "Tool notice"),
                            ),
                        ])),
                    )
                }.reviewRoot()
            }
        }
    }

    #Preview { AboutSnapshots.snapshotPreviews }
#endif
