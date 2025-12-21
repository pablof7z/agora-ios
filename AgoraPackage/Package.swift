// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AgoraFeature",
    platforms: [.iOS(.v17)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "AgoraFeature",
            targets: ["AgoraFeature"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/pablof7z/NDKSwift", branch: "fix/gesture-conflict-issue-68"),
        .package(url: "https://github.com/breez/breez-sdk-spark-swift", branch: "main"),
        .package(url: "https://github.com/Electric-Coin-Company/MnemonicSwift", from: "2.2.0"),
        .package(url: "https://github.com/open-telemetry/opentelemetry-swift", from: "1.10.0"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "AgoraFeature",
            dependencies: [
                .product(name: "NDKSwiftCore", package: "NDKSwift"),
                .product(name: "NDKSwiftUI", package: "NDKSwift"),
                .product(name: "NDKSwiftNostrDB", package: "NDKSwift"),
                .product(name: "NDKSwiftCashu", package: "NDKSwift"),
                .product(name: "BreezSdkSpark", package: "breez-sdk-spark-swift"),
                .product(name: "MnemonicSwift", package: "MnemonicSwift"),
                .product(name: "OpenTelemetryProtocolExporterHTTP", package: "opentelemetry-swift"),
            ]
        ),
        .testTarget(
            name: "AgoraFeatureTests",
            dependencies: [
                "AgoraFeature"
            ]
        ),
    ]
)
