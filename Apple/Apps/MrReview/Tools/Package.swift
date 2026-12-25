// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MrReviewTools",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "mr-review", targets: ["MrReviewCommand"])],
    dependencies: [
        .package(path: "../API"),
        .package(path: "../Portable"),
        .package(path: "../MrReviewCore"),
        .package(
            url: "https://github.com/hummingbird-project/hummingbird.git",
            from: "2.29.0",
            traits: [],
        ),
        .package(
            url: "https://github.com/hummingbird-project/hummingbird-websocket.git",
            from: "2.8.1",
        ),
        .package(
            url: "https://github.com/swift-server/swift-service-lifecycle.git",
            from: "2.13.0",
        ),
        .package(url: "https://github.com/apple/swift-nio-ssl.git", from: "2.37.2"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.14.0"),
        .package(url: "https://github.com/apple/swift-http-types.git", from: "1.8.0", traits: []),
    ],
    targets: [
        .target(name: "MrReviewRender"),
        .target(name: "MrReviewServiceStorage"),
        .target(
            name: "MrReviewServiceCore",
            dependencies: [
                "MrReviewRender",
                "MrReviewServiceStorage",
                .product(name: "MrReviewAPI", package: "API"),
                .product(name: "MrReviewDocuments", package: "Portable"),
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "HummingbirdCore", package: "hummingbird"),
                .product(name: "HummingbirdTLS", package: "hummingbird"),
                .product(name: "HummingbirdWebSocket", package: "hummingbird-websocket"),
                .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
        ),
        .executableTarget(name: "MrReviewCommand", dependencies: ["MrReviewServiceCore"]),
        .testTarget(name: "MrReviewServiceCoreTests", dependencies: [
            .product(name: "MrReviewCore", package: "MrReviewCore"),
            .product(name: "HummingbirdTesting", package: "hummingbird"),
            .product(name: "Hummingbird", package: "hummingbird"),
            .product(name: "HTTPTypes", package: "swift-http-types"),
            "MrReviewRender",
            "MrReviewServiceCore",
            "MrReviewServiceStorage",
            .product(name: "MrReviewAPI", package: "API"),
            .product(name: "MrReviewDocuments", package: "Portable"),
        ]),
    ],
)
