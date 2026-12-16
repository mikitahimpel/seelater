// swift-tools-version: 6.2
import PackageDescription

// The Inbox, search and a link's screen on iPhone, opening a link on another device, and the
// live stream that keeps them current while the app is in the foreground (`GET /events`, with
// the catch-up `GET /links?updatedSince=` after a gap).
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
