// swift-tools-version: 6.2
import CompilerPluginSupport
import PackageDescription

let runtime = "fake-runtime"
let package = Package(
    name: "Fixture",
    dependencies: [
        .package(path: "../SharedAPI"),
        .package(url: "https://github.com/example/fake-runtime", exact: "1.0.0"),
        .package(url: "https://github.com/example/fake-syntax", exact: "1.0.0"),
        .package(url: "https://github.com/example/test-support", exact: "1.0.0"),
    ],
    targets: [
        .target(
            name: "Shipping",
            dependencies: [
                .target(name: "Feature"),
                .product(name: "Wire", package: "SharedAPI"),
            ],
        ),
        .target(
            name: "Feature",
            dependencies: [
                .target(name: "FixtureMacro"),
                .product(name: "FakeRuntime", package: runtime),
            ],
        ),
        .macro(
            name: "FixtureMacro",
            dependencies: [
                .product(name: "FakeSyntax", package: "fake-syntax"),
            ],
        ),
        .testTarget(
            name: "FixtureTests",
            dependencies: [
                .target(name: "Shipping"),
                .product(name: "TestSupport", package: "test-support"),
            ],
        ),
    ],
)
