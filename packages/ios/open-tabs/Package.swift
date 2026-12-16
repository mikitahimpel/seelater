// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashOpenTabs",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashOpenTabs", targets: ["StashOpenTabs"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "StashOpenTabs",
            dependencies: [
                .product(name: "StashAPI", package: "api"),
                .product(name: "StashPlatform", package: "platform"),
                .product(name: "StashUI", package: "ui"),
            ]
        ),
        .testTarget(name: "StashOpenTabsTests", dependencies: ["StashOpenTabs"]),
    ]
)
