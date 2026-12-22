// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MrReviewAPI",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [.library(name: "MrReviewAPI", targets: ["MrReviewAPI"])],
    targets: [
        .target(name: "MrReviewAPI"),
        .testTarget(name: "MrReviewAPITests", dependencies: ["MrReviewAPI"]),
    ],
)
