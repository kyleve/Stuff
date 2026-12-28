// swift-tools-version: 6.2
import PackageDescription

/// The host suite shares the service's API package. Loading the root package
/// here would define MrReviewAPI twice in the same graph.
let package = Package(
    name: "MrReviewCore",
    platforms: [.macOS(.v26)],
    products: [.library(name: "MrReviewCore", targets: ["MrReviewCore"])],
    dependencies: [.package(path: "../API")],
    targets: [
        .target(
            name: "MrReviewCore",
            dependencies: [.product(name: "MrReviewAPI", package: "API")],
            path: "Sources",
            exclude: ["ReviewCredits.swift"],
        ),
    ],
)
