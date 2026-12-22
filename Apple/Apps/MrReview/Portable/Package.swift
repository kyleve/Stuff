// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MrReviewPortable",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "mr-review-check", targets: ["MrReviewCheck"]),
        .library(name: "MrReviewDocuments", targets: ["MrReviewDocuments"]),
    ],
    dependencies: [
        .package(path: "../API"),
        .package(url: "https://github.com/swiftlang/swift-markdown.git", exact: "0.9.0"),
    ],
    targets: [
        .target(name: "CArchive"),
        .executableTarget(name: "MrReviewCheck", dependencies: ["MrReviewDocuments"]),
        .systemLibrary(name: "COpenSSL", providers: [.apt(["libssl-dev"])]),
        .target(
            name: "MrReviewDocuments",
            dependencies: [
                "CArchive",
                .product(name: "MrReviewAPI", package: "API"),
                .product(name: "Markdown", package: "swift-markdown"),
                .target(name: "COpenSSL", condition: .when(platforms: [.linux])),
            ],
        ),
        .testTarget(name: "MrReviewDocumentsTests", dependencies: [
            "MrReviewDocuments",
            .product(name: "MrReviewAPI", package: "API"),
        ]),
    ],
)
