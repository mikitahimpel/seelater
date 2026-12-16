// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashAuth",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashAuth", targets: ["StashAuth"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "StashAuth",
            dependencies: [
                .product(name: "StashAPI", package: "api"),
                .product(name: "StashPlatform", package: "platform"),
                .product(name: "StashUI", package: "ui"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "StashAuthTests", dependencies: ["StashAuth"]),
    ]
)
