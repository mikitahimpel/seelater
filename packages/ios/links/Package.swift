// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashLinks",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashLinks", targets: ["StashLinks"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "StashLinks",
            dependencies: [
                .product(name: "StashAPI", package: "api"),
                .product(name: "StashPlatform", package: "platform"),
                .product(name: "StashUI", package: "ui"),
            ],
            resources: [.copy("Resources/DemoPictures")]
        ),
        .testTarget(name: "StashLinksTests", dependencies: ["StashLinks"]),
    ]
)
