// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "AgoraFeature",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "AgoraFeature",
            targets: ["AgoraFeature"]
        ),
    ],
    dependencies: [
        .package(path: "/Users/pablofernandez/Work/NDKSwift-z94ws0"),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "AgoraFeature",
            dependencies: [
                .product(name: "NDKSwiftCore", package: "NDKSwift-z94ws0"),
                .product(name: "NDKSwiftUI", package: "NDKSwift-z94ws0"),
                .product(name: "NDKSwiftSQLite", package: "NDKSwift-z94ws0"),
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
